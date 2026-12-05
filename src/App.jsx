import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import {
  collection,
  onSnapshot,
  addDoc,
  updateDoc,
  deleteDoc,
  doc,
  serverTimestamp,
  writeBatch
} from 'firebase/firestore'
import {
  signInWithEmailAndPassword,
  signOut,
  onAuthStateChanged,
  setPersistence,
  browserLocalPersistence
} from 'firebase/auth'
import { db, auth } from './firebase'
import './App.css'

const STATUSES = ['Available', 'Occupied', 'Cleaning Required']
const BED_PATTERN = /^[A-Za-z0-9][A-Za-z0-9 _-]{1,19}$/

const statusClass = (status) => {
  if (status === 'Available') return 'status-available'
  if (status === 'Occupied') return 'status-occupied'
  if (status === 'Cleaning Required') return 'status-cleaning'
  return 'status-unknown'
}

const normalizeBedNumber = (value) => value.trim().replace(/\s+/g, ' ')

const validateBedNumber = (value, beds, ignoreId = null) => {
  const cleaned = normalizeBedNumber(value)

  if (!cleaned) return 'Bed number is required.'

  if (!BED_PATTERN.test(cleaned)) {
    return 'Use 2-20 characters: letters, numbers, spaces, hyphens or underscores (e.g. BED-106).'
  }

  const duplicate = beds.some(
    (b) =>
      b.id !== ignoreId &&
      String(b.bedNumber || '').trim().toLowerCase() === cleaned.toLowerCase()
  )

  return duplicate ? `Bed "${cleaned}" already exists.` : ''
}

const authErrorMessage = (code) => {
  switch (code) {
    case 'auth/invalid-email':
      return 'Please enter a valid email address.'
    case 'auth/invalid-credential':
    case 'auth/wrong-password':
    case 'auth/user-not-found':
      return 'Email or password is incorrect.'
    case 'auth/user-disabled':
      return 'This account has been disabled. Contact the administrator.'
    case 'auth/too-many-requests':
      return 'Too many failed attempts. Please wait a few minutes and try again.'
    case 'auth/network-request-failed':
      return 'Network error. Check your internet connection and try again.'
    default:
      return 'Could not sign in. Please try again.'
  }
}

const firestoreErrorMessage = (error, fallback) => {
  if (error && error.code === 'permission-denied') {
    return 'Permission denied. Please sign in again.'
  }

  if (error && error.code === 'unavailable') {
    return 'Network error. Please try again.'
  }

  return fallback
}

const getAlertDetails = (bedNumber, oldStatus, newStatus) => {
  const message =
    newStatus === 'Cleaning Required'
      ? `${bedNumber} requires cleaning`
      : `${bedNumber} status changed from ${oldStatus} to ${newStatus}`

  const type =
    newStatus === 'Cleaning Required'
      ? 'cleaning_required'
      : newStatus === 'Available'
        ? 'bed_available'
        : 'status_changed'

  return { message, type }
}

function Toast({ toast, onClose }) {
  useEffect(() => {
    const timer = setTimeout(() => onClose(toast.id), 4000)
    return () => clearTimeout(timer)
  }, [toast.id, onClose])

  return (
    <div className={`toast toast-${toast.type}`} role="status">
      <span>{toast.text}</span>
      <button
        type="button"
        aria-label="Dismiss"
        onClick={() => onClose(toast.id)}
      >
        ×
      </button>
    </div>
  )
}

function App() {
  // Auth
  const [user, setUser] = useState(null)
  const [authLoading, setAuthLoading] = useState(true)
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [loginError, setLoginError] = useState('')
  const [loggingIn, setLoggingIn] = useState(false)

  // Beds
  const [beds, setBeds] = useState([])
  const [loading, setLoading] = useState(true)
  const [loadError, setLoadError] = useState('')

  // Bed History
  const [history, setHistory] = useState([])
  const [historyLoading, setHistoryLoading] = useState(true)
  const [historyError, setHistoryError] = useState('')
// AI Predictions
const [aiData, setAiData] = useState(null)
const [aiLoading, setAiLoading] = useState(false)
const [aiError, setAiError] = useState('')
  // Add form
  const [newBedNumber, setNewBedNumber] = useState('')
  const [newBedStatus, setNewBedStatus] = useState('Available')
  const [addError, setAddError] = useState('')
  const [adding, setAdding] = useState(false)
// Alerts
const [alerts, setAlerts] = useState([])
const [alertsLoading, setAlertsLoading] = useState(true)
const [alertsError, setAlertsError] = useState('')
  // Edit / delete
  const [editingId, setEditingId] = useState(null)
  const [editNumber, setEditNumber] = useState('')
  const [editStatus, setEditStatus] = useState('Available')
  const [editError, setEditError] = useState('')
  const [busyId, setBusyId] = useState(null)
  const [deleteTarget, setDeleteTarget] = useState(null)
  const [deleting, setDeleting] = useState(false)

  // Notifications
  const [toasts, setToasts] = useState([])
  const toastCounter = useRef(0)

  const topRef = useRef(null)
  const bedsRef = useRef(null)
  const historySectionRef = useRef(null)
const alertsSectionRef = useRef(null)
const aiSectionRef = useRef(null)
  const notify = (type, text) => {
    toastCounter.current += 1
    const id = toastCounter.current
    setToasts((prev) => [...prev, { id, type, text }])
  }
const loadAiPredictions = async () => {
  setAiLoading(true)
  setAiError('')

  try {
    const response = await fetch(
      'http://127.0.0.1:5000/api/predictions'
    )

    const result = await response.json()

    if (!response.ok || !result.success) {
      throw new Error(result.message || 'AI prediction failed')
    }

    setAiData(result)
  } catch (error) {
    setAiError(error.message || 'Could not connect to AI Server')
  } finally {
    setAiLoading(false)
  }
}
  const dismissToast = useCallback((id) => {
    setToasts((prev) => prev.filter((t) => t.id !== id))
  }, [])

  // Persistent auth state
  useEffect(() => {
    const unsubscribe = onAuthStateChanged(auth, (currentUser) => {
      setUser(currentUser)
      setAuthLoading(false)
    })

    return () => unsubscribe()
  }, [])

  const uid = user ? user.uid : null

  // Live beds listener
  useEffect(() => {
    if (!uid) {
      setBeds([])
      setLoading(false)
      return undefined
    }

    setLoading(true)

    const unsubscribe = onSnapshot(
      collection(db, 'beds'),
      (snapshot) => {
        setBeds(snapshot.docs.map((d) => ({ id: d.id, ...d.data() })))
        setLoadError('')
        setLoading(false)
      },
      (error) => {
        console.error('Firestore error:', error)
        setLoadError(firestoreErrorMessage(error, 'Could not load beds.'))
        setLoading(false)
      }
    )

    return () => unsubscribe()
  }, [uid])

  // Live bed history listener
  useEffect(() => {
    if (!uid) {
      setHistory([])
      setHistoryLoading(false)
      return undefined
    }

    setHistoryLoading(true)

    const unsubscribe = onSnapshot(
      collection(db, 'bedHistory'),
      (snapshot) => {
        const records = snapshot.docs.map((d) => ({
          id: d.id,
          ...d.data()
        }))

        records.sort((a, b) => {
          const timeA = a.createdAt?.toMillis?.() || 0
          const timeB = b.createdAt?.toMillis?.() || 0
          return timeB - timeA
        })

        setHistory(records)
        setHistoryError('')
        setHistoryLoading(false)
      },
      (error) => {
        console.error('History error:', error)
        setHistoryError(
          firestoreErrorMessage(error, 'Could not load bed history.')
        )
        setHistoryLoading(false)
      }
    )

    return () => unsubscribe()
  }, [uid])
// Live alerts listener
useEffect(() => {
  if (!uid) {
    setAlerts([])
    setAlertsLoading(false)
    return undefined
  }

  setAlertsLoading(true)

  const unsubscribe = onSnapshot(
    collection(db, 'alerts'),
    (snapshot) => {
      const records = snapshot.docs.map((d) => ({
        id: d.id,
        ...d.data()
      }))

      records.sort((a, b) => {
        const timeA = a.createdAt?.toMillis?.() || 0
        const timeB = b.createdAt?.toMillis?.() || 0
        return timeB - timeA
      })

      setAlerts(records)
      setAlertsError('')
      setAlertsLoading(false)
    },
    (error) => {
      console.error('Alerts error:', error)
      setAlertsError(
        firestoreErrorMessage(error, 'Could not load alerts.')
      )
      setAlertsLoading(false)
    }
  )

  return () => unsubscribe()
}, [uid])
  // Close delete dialog with Escape
  useEffect(() => {
    if (!deleteTarget) return undefined

    const onKey = (e) => {
      if (e.key === 'Escape' && !deleting) {
        setDeleteTarget(null)
      }
    }

    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [deleteTarget, deleting])

  // Sort beds
  const sortedBeds = useMemo(
    () =>
      [...beds].sort((a, b) =>
        String(a.bedNumber || a.id).localeCompare(
          String(b.bedNumber || b.id),
          undefined,
          {
            numeric: true,
            sensitivity: 'base'
          }
        )
      ),
    [beds]
  )

  const available = beds.filter((b) => b.status === 'Available').length
  const occupied = beds.filter((b) => b.status === 'Occupied').length
  const cleaning = beds.filter((b) => b.status === 'Cleaning Required').length

  // Login
  const handleLogin = async (e) => {
    e.preventDefault()
    setLoginError('')
    setLoggingIn(true)

    try {
      await setPersistence(auth, browserLocalPersistence)
      await signInWithEmailAndPassword(auth, email.trim(), password)
      setPassword('')
    } catch (error) {
      console.error(error)
      setLoginError(authErrorMessage(error.code))
    } finally {
      setLoggingIn(false)
    }
  }

  // Logout
  const handleLogout = async () => {
    try {
      await signOut(auth)
      setBeds([])
      setHistory([])
      setLoading(true)
      setHistoryLoading(true)
      setEditingId(null)
      setDeleteTarget(null)
      setToasts([])
    } catch (error) {
      console.error(error)
      notify('error', 'Could not sign out. Please try again.')
    }
  }

  // Add bed
  const handleAddBed = async (e) => {
    e.preventDefault()

    const error = validateBedNumber(newBedNumber, beds)

    if (error) {
      setAddError(error)
      return
    }

    setAddError('')
    setAdding(true)

    try {
      const bedNumber = normalizeBedNumber(newBedNumber)

      await addDoc(collection(db, 'beds'), {
        bedNumber,
        status: newBedStatus,
        createdAt: serverTimestamp()
      })

      setNewBedNumber('')
      setNewBedStatus('Available')
      notify('success', `Bed ${bedNumber} added successfully.`)
    } catch (err) {
      console.error(err)
      notify('error', firestoreErrorMessage(err, 'Could not add bed.'))
    } finally {
      setAdding(false)
    }
  }

  // Update bed status + alert + history
  const handleUpdateBed = async (bed, status) => {
    if (bed.status === status) return

    setBusyId(bed.id)

    try {
      const bedNumber = bed.bedNumber || bed.id
      const oldStatus = bed.status

      const batch = writeBatch(db)

      batch.update(doc(db, 'beds', bed.id), {
        status,
        updatedAt: serverTimestamp()
      })

      const alertRef = doc(collection(db, 'alerts'))
      const historyRef = doc(collection(db, 'bedHistory'))

      const { message, type } = getAlertDetails(
        bedNumber,
        oldStatus,
        status
      )

      batch.set(alertRef, {
        bedId: bed.id,
        bedNumber,
        type,
        message,
        createdAt: serverTimestamp(),
        isRead: false
      })

      batch.set(historyRef, {
        bedId: bed.id,
        bedNumber,
        oldStatus,
        newStatus: status,
        source: 'React',
        createdAt: serverTimestamp()
      })

      await batch.commit()

      notify('success', `${bedNumber} is now ${status}.`)
    } catch (err) {
      console.error(err)
      notify(
        'error',
        firestoreErrorMessage(err, 'Could not update bed status.')
      )
    } finally {
      setBusyId(null)
    }
  }

  // Start editing
  const startEdit = (bed) => {
    setEditingId(bed.id)
    setEditNumber(bed.bedNumber || '')
    setEditStatus(STATUSES.includes(bed.status) ? bed.status : 'Available')
    setEditError('')
  }

  const cancelEdit = () => {
    setEditingId(null)
    setEditError('')
  }

  // Save bed edit + history if status changes
  const handleSaveEdit = async (bed) => {
    const error = validateBedNumber(editNumber, beds, bed.id)

    if (error) {
      setEditError(error)
      return
    }

    const bedNumber = normalizeBedNumber(editNumber)
    const oldStatus = bed.status
    const statusChanged = editStatus !== oldStatus

    if (bedNumber === bed.bedNumber && !statusChanged) {
      cancelEdit()
      return
    }

    setBusyId(bed.id)

    try {
      if (statusChanged) {
        const batch = writeBatch(db)

        batch.update(doc(db, 'beds', bed.id), {
          bedNumber,
          status: editStatus,
          updatedAt: serverTimestamp()
        })

        const alertRef = doc(collection(db, 'alerts'))
        const historyRef = doc(collection(db, 'bedHistory'))

        const { message, type } = getAlertDetails(
          bedNumber,
          oldStatus,
          editStatus
        )

        batch.set(alertRef, {
          bedId: bed.id,
          bedNumber,
          type,
          message,
          createdAt: serverTimestamp(),
          isRead: false
        })

        batch.set(historyRef, {
          bedId: bed.id,
          bedNumber,
          oldStatus,
          newStatus: editStatus,
          source: 'React',
          createdAt: serverTimestamp()
        })

        await batch.commit()
      } else {
        await updateDoc(doc(db, 'beds', bed.id), {
          bedNumber,
          updatedAt: serverTimestamp()
        })
      }

      notify('success', `Bed ${bedNumber} updated successfully.`)
      cancelEdit()
    } catch (err) {
      console.error(err)
      setEditError(
        firestoreErrorMessage(err, 'Could not save changes.')
      )
    } finally {
      setBusyId(null)
    }
  }

  // Delete bed
  const handleConfirmDelete = async () => {
    if (!deleteTarget) return

    setDeleting(true)

    try {
      await deleteDoc(doc(db, 'beds', deleteTarget.id))

      notify(
        'success',
        `Bed ${deleteTarget.bedNumber || deleteTarget.id} deleted.`
      )

      if (editingId === deleteTarget.id) {
        cancelEdit()
      }

      setDeleteTarget(null)
    } catch (err) {
      console.error(err)
      notify('error', firestoreErrorMessage(err, 'Could not delete bed.'))
    } finally {
      setDeleting(false)
    }
  }
// Mark one alert as read
const handleMarkAlertRead = async (alertId) => {
  try {
    await updateDoc(doc(db, 'alerts', alertId), {
      isRead: true
    })
  } catch (error) {
    console.error(error)
    notify('error', 'Could not update alert.')
  }
}

// Mark all alerts as read
const handleMarkAllAlertsRead = async () => {
  const unreadAlerts = alerts.filter((alert) => !alert.isRead)

  if (unreadAlerts.length === 0) return

  try {
    const batch = writeBatch(db)

    unreadAlerts.forEach((alert) => {
      batch.update(doc(db, 'alerts', alert.id), {
        isRead: true
      })
    })

    await batch.commit()
    notify('success', 'All alerts marked as read.')
  } catch (error) {
    console.error(error)
    notify('error', 'Could not update alerts.')
  }
}
  // Scroll navigation
  const scrollTo = (ref) => {
    if (ref.current) {
      ref.current.scrollIntoView({
        behavior: 'smooth',
        block: 'start'
      })
    }
  }

  // Loading screen
  if (authLoading) {
    return (
      <div className="login-page">
        <p className="message">Loading SmartCare...</p>
      </div>
    )
  }

  // Login screen
  if (!user) {
    return (
      <div className="login-page">
        <form className="login-card" onSubmit={handleLogin}>
          <h1>SmartCare</h1>
          <p>Hospital Management Login</p>

          <label htmlFor="login-email">Email</label>
          <input
            id="login-email"
            type="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            placeholder="Enter your email"
            autoComplete="email"
            required
          />

          <label htmlFor="login-password">Password</label>
          <input
            id="login-password"
            type="password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            placeholder="Enter your password"
            autoComplete="current-password"
            required
          />

          {loginError && (
            <p className="login-error">{loginError}</p>
          )}

          <button type="submit" disabled={loggingIn}>
            {loggingIn ? 'Signing in...' : 'Sign In'}
          </button>
        </form>
      </div>
    )
  }

  // Main dashboard
  return (
    <div className="dashboard">
      <aside className="sidebar">
        <div className="brand">
          <div className="brand-icon">✚</div>
          <div>
            <h2>SmartCare</h2>
            <span>Hospital System</span>
          </div>
        </div>

        <p className="menu-title">MAIN MENU</p>

        <button
          type="button"
          className="menu-item active"
          onClick={() => scrollTo(topRef)}
        >
          ▦ Dashboard
        </button>

        <button
          type="button"
          className="menu-item"
          onClick={() => scrollTo(bedsRef)}
        >
          ▣ Bed Management
        </button>

        <button
          type="button"
          className="menu-item"
          onClick={() => scrollTo(historySectionRef)}
        >
          ◷ Bed History
        </button>

        <button
  type="button"
  className="menu-item"
  onClick={() => scrollTo(alertsSectionRef)}
>
  ⚑ Alerts
  {alerts.filter((alert) => !alert.isRead).length > 0 && (
    <span className="alert-count">
      {alerts.filter((alert) => !alert.isRead).length}
    </span>
  )}
</button>

        <button
  type="button"
  className="menu-item"
  onClick={() => {
    scrollTo(aiSectionRef)
    if (!aiData && !aiLoading) {
      loadAiPredictions()
    }
  }}
>
  ▥ AI Predictions
</button>

        <div className="sidebar-bottom">
          <div className="online-dot"></div>
          System Connected
          <span>Firebase Live</span>
        </div>
      </aside>

      <main className="main-content" ref={topRef}>
        <header className="topbar">
          <div>
            <h1>Hospital Dashboard</h1>
            <p>Monitor and manage hospital beds in real time</p>
          </div>

          <div className="topbar-actions">
            <div className="admin">
              <div className="avatar">
                {(user.email || 'A').charAt(0).toUpperCase()}
              </div>

              <div>
                <strong>Administrator</strong>
                <small>{user.email}</small>
              </div>
            </div>

            <button
              type="button"
              className="logout-btn"
              onClick={handleLogout}
            >
              Log out
            </button>
          </div>
        </header>

        <section className="welcome">
          <div>
            <span>HOSPITAL MANAGEMENT</span>
            <h2>Bed Monitoring Overview</h2>
            <p>
              Track bed availability and occupancy across the hospital.
            </p>
          </div>

          <div className="welcome-icon">✚</div>
        </section>

        {/* Statistics */}
        <section className="stats">
          <div className="stat-card">
            <div className="stat-icon blue">▦</div>
            <p>Total Beds</p>
            <h2>{beds.length}</h2>
            <small>Registered beds</small>
          </div>

          <div className="stat-card">
            <div className="stat-icon green">✓</div>
            <p>Available Beds</p>
            <h2>{available}</h2>
            <small>Ready for patients</small>
          </div>

          <div className="stat-card">
            <div className="stat-icon orange">♙</div>
            <p>Occupied Beds</p>
            <h2>{occupied}</h2>
            <small>Currently occupied</small>
          </div>

          <div className="stat-card">
            <div className="stat-icon red">◷</div>
            <p>Cleaning Required</p>
            <h2>{cleaning}</h2>
            <small>Awaiting cleaning</small>
          </div>
        </section>

        {/* Add New Bed */}
        <section className="table-section add-section">
          <div className="section-heading">
            <div>
              <h2>Add New Bed</h2>
              <p>Register a new hospital bed</p>
            </div>
          </div>

          <form
            className="bed-form"
            onSubmit={handleAddBed}
            noValidate
          >
            <input
              type="text"
              placeholder="Enter Bed Number (BED-106)"
              value={newBedNumber}
              onChange={(e) => {
                setNewBedNumber(e.target.value)
                if (addError) setAddError('')
              }}
              maxLength={20}
              aria-label="Bed number"
              aria-invalid={Boolean(addError)}
            />

            <select
              value={newBedStatus}
              onChange={(e) => setNewBedStatus(e.target.value)}
              aria-label="Bed status"
            >
              {STATUSES.map((s) => (
                <option key={s} value={s}>
                  {s}
                </option>
              ))}
            </select>

            <button
              type="submit"
              className="btn-primary"
              disabled={adding}
            >
              {adding ? 'Adding...' : 'Add Bed'}
            </button>
          </form>

          {addError && (
            <p className="form-error">{addError}</p>
          )}
        </section>

        {/* Bed Management */}
        <section className="table-section" ref={bedsRef}>
          <div className="section-heading">
            <div>
              <h2>Bed Management</h2>
              <p>Current status of all registered beds</p>
            </div>

            <span className="live-label">● LIVE DATA</span>
          </div>

          {loading ? (
            <p className="message">Loading beds...</p>
          ) : loadError ? (
            <p className="message form-error">{loadError}</p>
          ) : beds.length === 0 ? (
            <p className="message">
              No beds yet. Add your first bed above.
            </p>
          ) : (
            <div className="table-wrapper">
              <table>
                <thead>
                  <tr>
                    <th>BED NUMBER</th>
                    <th>STATUS</th>
                    <th>DATABASE ID</th>
                    <th>ACTIONS</th>
                  </tr>
                </thead>

                <tbody>
                  {sortedBeds.map((bed) => {
                    const isEditing = editingId === bed.id
                    const isBusy = busyId === bed.id

                    return (
                      <tr key={bed.id}>
                        <td>
                          {isEditing ? (
                            <>
                              <input
                                type="text"
                                className="edit-input"
                                value={editNumber}
                                onChange={(e) => {
                                  setEditNumber(e.target.value)
                                  if (editError) setEditError('')
                                }}
                                maxLength={20}
                                aria-label="Edit bed number"
                                autoFocus
                              />

                              {editError && (
                                <p className="form-error small">
                                  {editError}
                                </p>
                              )}
                            </>
                          ) : (
                            <strong>{bed.bedNumber || bed.id}</strong>
                          )}
                        </td>

                        <td>
                          {isEditing ? (
                            <select
                              value={editStatus}
                              onChange={(e) =>
                                setEditStatus(e.target.value)
                              }
                              aria-label="Edit bed status"
                            >
                              {STATUSES.map((s) => (
                                <option key={s} value={s}>
                                  {s}
                                </option>
                              ))}
                            </select>
                          ) : (
                            <div className="status-cell">
                              <span
                                className={`status ${statusClass(bed.status)}`}
                              >
                                {bed.status || 'Unknown'}
                              </span>

                              <select
                                value={
                                  STATUSES.includes(bed.status)
                                    ? bed.status
                                    : 'Available'
                                }
                                onChange={(e) =>
                                  handleUpdateBed(bed, e.target.value)
                                }
                                disabled={isBusy}
                                aria-label={`Change status of ${
                                  bed.bedNumber || bed.id
                                }`}
                              >
                                {STATUSES.map((s) => (
                                  <option key={s} value={s}>
                                    {s}
                                  </option>
                                ))}
                              </select>
                            </div>
                          )}
                        </td>

                        <td className="database-id">{bed.id}</td>

                        <td>
                          <div className="row-actions">
                            {isEditing ? (
                              <>
                                <button
                                  type="button"
                                  className="btn-primary small"
                                  onClick={() => handleSaveEdit(bed)}
                                  disabled={isBusy}
                                >
                                  {isBusy ? 'Saving...' : 'Save'}
                                </button>

                                <button
                                  type="button"
                                  className="btn-ghost small"
                                  onClick={cancelEdit}
                                  disabled={isBusy}
                                >
                                  Cancel
                                </button>
                              </>
                            ) : (
                              <>
                                <button
                                  type="button"
                                  className="btn-ghost small"
                                  onClick={() => startEdit(bed)}
                                  disabled={isBusy}
                                >
                                  Edit
                                </button>

                                <button
                                  type="button"
                                  className="btn-danger small"
                                  onClick={() => setDeleteTarget(bed)}
                                  disabled={isBusy}
                                >
                                  Delete
                                </button>
                              </>
                            )}
                          </div>
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>
          )}
        </section>

        {/* Bed History */}
        <section
          className="table-section"
          ref={historySectionRef}
        >
          <div className="section-heading">
            <div>
              <h2>Bed History</h2>
              <p>Complete record of bed status changes</p>
            </div>

            <span className="live-label">● LIVE DATA</span>
          </div>

          {historyLoading ? (
            <p className="message">Loading history...</p>
          ) : historyError ? (
            <p className="message form-error">{historyError}</p>
          ) : history.length === 0 ? (
            <p className="message">
              No history records available yet.
            </p>
          ) : (
            <div className="table-wrapper">
              <table>
                <thead>
                  <tr>
                    <th>BED NUMBER</th>
                    <th>OLD STATUS</th>
                    <th>NEW STATUS</th>
                    <th>SOURCE</th>
                    <th>DATE &amp; TIME</th>
                  </tr>
                </thead>

                <tbody>
                  {history.map((record) => (
                    <tr key={record.id}>
                      <td>
                        <strong>
                          {record.bedNumber || 'Unknown'}
                        </strong>
                      </td>

                      <td>
                        <span
                          className={`status ${statusClass(record.oldStatus)}`}
                        >
                          {record.oldStatus || 'Unknown'}
                        </span>
                      </td>

                      <td>
                        <span
                          className={`status ${statusClass(record.newStatus)}`}
                        >
                          {record.newStatus || 'Unknown'}
                        </span>
                      </td>

                      <td>
                        <span className="source-label">
                          {record.source || 'Unknown'}
                        </span>
                      </td>

                      <td>
                        {record.createdAt?.toDate
                          ? record.createdAt.toDate().toLocaleString()
                          : 'Pending'}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </section>
{/* Alerts Section */}
<section
  className="table-section"
  ref={alertsSectionRef}
>
  <div className="section-heading">
    <div>
      <h2>Alerts & Notifications</h2>
      <p>Monitor hospital bed notifications</p>
    </div>

    <button
      type="button"
      className="btn-primary small"
      onClick={handleMarkAllAlertsRead}
      disabled={alerts.every((alert) => alert.isRead) || alerts.length === 0}
    >
      Mark All as Read
    </button>
  </div>

  {alertsLoading ? (
    <p className="message">Loading alerts...</p>
  ) : alertsError ? (
    <p className="message form-error">{alertsError}</p>
  ) : alerts.length === 0 ? (
    <p className="message">No alerts available yet.</p>
  ) : (
    <div className="table-wrapper">
      <table>
        <thead>
          <tr>
            <th>BED NUMBER</th>
            <th>MESSAGE</th>
            <th>DATE & TIME</th>
            <th>STATUS</th>
            <th>ACTION</th>
          </tr>
        </thead>

        <tbody>
          {alerts.map((alert) => (
            <tr key={alert.id}>
              <td>
                <strong>{alert.bedNumber || 'Unknown'}</strong>
              </td>

              <td>{alert.message || 'No message'}</td>

              <td>
                {alert.createdAt?.toDate
                  ? alert.createdAt.toDate().toLocaleString()
                  : 'Pending'}
              </td>

              <td>
                <span className={`status ${
                  alert.isRead ? 'status-available' : 'status-cleaning'
                }`}>
                  {alert.isRead ? 'Read' : 'Unread'}
                </span>
              </td>

              <td>
                {!alert.isRead ? (
                  <button
                    type="button"
                    className="btn-ghost small"
                    onClick={() => handleMarkAlertRead(alert.id)}
                  >
                    Mark as Read
                  </button>
                ) : (
                  <span>Completed</span>
                )}
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )}
</section>
{/* AI Predictions */}
<section
  className="table-section"
  ref={aiSectionRef}
>
  <div className="section-heading">
    <div>
      <h2>AI Bed Demand Prediction</h2>
      <p>7-day hospital bed occupancy forecast</p>
    </div>

    <button
      type="button"
      className="btn-primary small"
      onClick={loadAiPredictions}
      disabled={aiLoading}
    >
      {aiLoading ? 'Loading...' : 'Refresh Predictions'}
    </button>
  </div>

  {aiLoading ? (
    <p className="message">Generating AI predictions...</p>
  ) : aiError ? (
    <p className="message form-error">{aiError}</p>
  ) : !aiData ? (
    <p className="message">
      Click Refresh Predictions to load AI predictions.
    </p>
  ) : aiData.mode === 'DEMO' ? (
    <div className="message">
      <h3>AI Forecast Not Ready Yet</h3>
      <p>{aiData.message}</p>
      <p>
        Available training records: {aiData.training_days}
      </p>
    </div>
  ) : (
    <>
      <p className="message">{aiData.message}</p>

      <div className="table-wrapper">
        <table>
          <thead>
            <tr>
              <th>DATE</th>
              <th>PREDICTED OCCUPIED</th>
              <th>TOTAL BEDS</th>
              <th>OCCUPANCY RATE</th>
            </tr>
          </thead>

          <tbody>
            {aiData.predictions.map((prediction) => (
              <tr key={prediction.date}>
                <td>{prediction.date}</td>
                <td>{prediction.predicted_occupied}</td>
                <td>{prediction.total_beds}</td>
                <td>{prediction.occupancy_rate}%</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </>
  )}
</section>
        <footer>
          SmartCare Hospital System © 2026
          <span>Powered by Firebase</span>
        </footer>
      </main>

      {/* Delete confirmation */}
      {deleteTarget && (
        <div
          className="modal-overlay"
          onClick={() => {
            if (!deleting) setDeleteTarget(null)
          }}
        >
          <div
            className="modal"
            role="dialog"
            aria-modal="true"
            aria-labelledby="delete-title"
            onClick={(e) => e.stopPropagation()}
          >
            <h3 id="delete-title">Delete bed?</h3>

            <p>
              Bed{' '}
              <strong>
                {deleteTarget.bedNumber || deleteTarget.id}
              </strong>{' '}
              will be permanently removed. This cannot be undone.
            </p>

            <div className="modal-actions">
              <button
                type="button"
                className="btn-ghost"
                onClick={() => setDeleteTarget(null)}
                disabled={deleting}
              >
                Cancel
              </button>

              <button
                type="button"
                className="btn-danger solid"
                onClick={handleConfirmDelete}
                disabled={deleting}
              >
                {deleting ? 'Deleting...' : 'Delete bed'}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Toast notifications */}
      <div className="toast-container" aria-live="polite">
        {toasts.map((t) => (
          <Toast
            key={t.id}
            toast={t}
            onClose={dismissToast}
          />
        ))}
      </div>
    </div>
  )
}

export default App