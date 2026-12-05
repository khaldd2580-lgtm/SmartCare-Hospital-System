import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/bed.dart';
import '../models/user_role.dart';
import '../services/bed_repository.dart';
import '../services/error_messages.dart';
import 'alerts_screen.dart';
import 'bed_history_screen.dart';
import 'ai_predictions_screen.dart';

const Color _kPrimary = Color.fromARGB(255, 127, 8, 113);
const Color _kNavy = Color(0xFF172B4D);
const Color _kAvailable = Color(0xFF16865B);
const Color _kOccupied = Color(0xFFD94B4B);
const Color _kCleaning = Color(0xFFE69A27);
const String _filterAll = 'All Beds';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.role});

  /// Verified role of the signed-in account (admin or nurse). Both roles can
  /// view beds and change their status; nothing else is offered in the app.
  final UserRole role;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final BedRepository _repository = BedRepository();
  final Set<String> _updatingBedIds = {};
  String _filter = _filterAll;

  Future<void> _updateStatus(Bed bed, String newStatus) async {
    setState(() => _updatingBedIds.add(bed.id));

    try {
      await _repository.updateBedStatus(bedId: bed.id, newStatus: newStatus);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${bed.bedNumber} set to $newStatus'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(bedErrorMessage(e)),
          backgroundColor: _kOccupied,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _updatingBedIds.remove(bed.id));
      }
    }
  }

  Future<void> _showStatusSheet(Bed bed) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Update ${bed.bedNumber}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: _kNavy,
                  ),
                ),
                const SizedBox(height: 16),
                ...BedStatus.all.map((status) {
                  final selected = bed.status == status;

                  return ListTile(
                    leading: Icon(
                      _statusIcon(status),
                      color: _statusColor(status),
                    ),
                    title: Text(status),
                    trailing: selected
                        ? const Icon(Icons.check_circle, color: _kPrimary)
                        : null,
                    onTap: () {
                      Navigator.pop(sheetContext);
                      if (!selected) {
                        _updateStatus(bed, status);
                      }
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                color: _kPrimary,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.local_hospital,
                      color: Colors.white,
                      size: 42,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'SmartCare Hospital',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      widget.role.label,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.dashboard),
                title: const Text('Dashboard'),
                selected: true,
                onTap: () => Navigator.pop(context),
              ),
              ListTile(
                leading: const Icon(Icons.bed),
                title: const Text('Bed Management'),
                onTap: () => Navigator.pop(context),
              ),
              ListTile(
                leading: const Icon(Icons.notifications),
                title: const Text('Alerts'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AlertsScreen(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('Bed History'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const BedHistoryScreen(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.auto_graph),
                title: const Text('AI Predictions'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AiPredictionsScreen(),
                    ),
                  );
                },
              ),
              const Spacer(),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Logout'),
                onTap: () async {
                  Navigator.pop(context);
                  await FirebaseAuth.instance.signOut();
                },
              ),
            ],
          ),
        ),
      ),
      backgroundColor: const Color(0xFFF4F7FA),
      appBar: AppBar(
        backgroundColor: _kPrimary,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'SmartCare',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              widget.role.label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Alerts',
            icon: const Icon(Icons.notifications_active_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AlertsScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
            },
          ),
        ],
      ),
      body: StreamBuilder<List<Bed>>(
        stream: _repository.streamBeds(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _ErrorView(
              error: snapshot.error,
              onRetry: () => setState(() {}),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const _LoadingView();
          }

          final beds = snapshot.data ?? [];

          if (beds.isEmpty) {
            return const _EmptyView();
          }

          final total = beds.length;
          final available = beds
              .where((b) => b.status == BedStatus.available)
              .length;
          final occupied = beds
              .where((b) => b.status == BedStatus.occupied)
              .length;
          final cleaning = beds
              .where((b) => b.status == BedStatus.cleaningRequired)
              .length;

          final visibleBeds = _filter == _filterAll
              ? beds
              : beds.where((b) => b.status == _filter).toList();

          return CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 20, 16, 4),
                  child: Text(
                    'Bed Overview',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: _kNavy,
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 260,
                    mainAxisExtent: 100,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  delegate: SliverChildListDelegate([
                    _StatCard(
                      label: 'Total Beds',
                      value: total,
                      icon: Icons.bed_outlined,
                      color: _kPrimary,
                    ),
                    _StatCard(
                      label: 'Available',
                      value: available,
                      icon: Icons.check_circle_outline,
                      color: _kAvailable,
                    ),
                    _StatCard(
                      label: 'Occupied',
                      value: occupied,
                      icon: Icons.person,
                      color: _kOccupied,
                    ),
                    _StatCard(
                      label: 'Cleaning Required',
                      value: cleaning,
                      icon: Icons.cleaning_services_outlined,
                      color: _kCleaning,
                    ),
                  ]),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [_filterAll, ...BedStatus.all].map((f) {
                      return ChoiceChip(
                        label: Text(f),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                      );
                    }).toList(),
                  ),
                ),
              ),
              if (visibleBeds.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: Text('No beds match this filter.')),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.all(16),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 300,
                          mainAxisExtent: 160,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final bed = visibleBeds[index];

                      return _BedCard(
                        bed: bed,
                        updating: _updatingBedIds.contains(bed.id),
                        onTap: () => _showStatusSheet(bed),
                      );
                    }, childCount: visibleBeds.length),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$value',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: _kNavy,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BedCard extends StatelessWidget {
  const _BedCard({
    required this.bed,
    required this.updating,
    required this.onTap,
  });

  final Bed bed;
  final bool updating;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(bed.status);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      elevation: 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: updating ? null : onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border(left: BorderSide(color: color, width: 5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.bed, color: color, size: 26),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      bed.bedNumber,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: _kNavy,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                bed.status,
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              Align(
                alignment: Alignment.centerRight,
                child: updating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Update status  ✎',
                        style: TextStyle(
                          color: _kPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('No beds found in Firestore.'));
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 56, color: _kOccupied),
            const SizedBox(height: 12),
            const Text(
              'Could not load beds',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: _kNavy,
              ),
            ),
            const SizedBox(height: 8),
            Text(error.toString(), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

Color _statusColor(String status) {
  switch (status) {
    case BedStatus.available:
      return _kAvailable;
    case BedStatus.occupied:
      return _kOccupied;
    case BedStatus.cleaningRequired:
      return _kCleaning;
    default:
      return Colors.grey;
  }
}

IconData _statusIcon(String status) {
  switch (status) {
    case BedStatus.available:
      return Icons.check_circle_outline;
    case BedStatus.occupied:
      return Icons.person;
    case BedStatus.cleaningRequired:
      return Icons.cleaning_services_outlined;
    default:
      return Icons.help_outline;
  }
}
