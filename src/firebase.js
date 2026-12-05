import { initializeApp } from "firebase/app";
import { getFirestore } from "firebase/firestore";
import { getAuth } from "firebase/auth";

const firebaseConfig = {
  apiKey: "AIzaSyDfm2O2Pfh4SsEJs3gaIdVdLQA91FQc3nc",
  authDomain: "smart-hospital-bed-monit-3cdae.firebaseapp.com",
  projectId: "smart-hospital-bed-monit-3cdae",
  storageBucket: "smart-hospital-bed-monit-3cdae.firebasestorage.app",
  messagingSenderId: "700333369611",
  appId: "1:700333369611:web:2abf1e987a76a412a6da0e"
};

const app = initializeApp(firebaseConfig);

export const db = getFirestore(app);
export const auth = getAuth(app);
