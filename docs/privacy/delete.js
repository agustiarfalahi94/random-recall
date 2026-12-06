/*
 * Random Recall — self-service account deletion in the browser.
 *
 * What this does, in this order:
 *   1. signs the visitor in with Google, or with email and password;
 *   2. deletes the Firestore tree at users/{uid} (the four subcollections the
 *      app writes, then the parent document);
 *   3. deletes the Firebase Authentication account itself;
 *   4. signs out and shows the result.
 *
 * This runs on the visitor's own credentials. The Firestore rules already allow
 * a signed-in user to write only `users/{their own uid}`, so the page cannot
 * reach anyone else's data, and no server, Cloud Function or Blaze plan is
 * needed. It mirrors lib/core/services/profile_service.dart.
 *
 * The page is a copy of this file in site/privacy/. Edit here, then copy.
 */

import { initializeApp } from "https://www.gstatic.com/firebasejs/10.14.1/firebase-app.js";
import {
  getAuth,
  onAuthStateChanged,
  signInWithEmailAndPassword,
  signInWithPopup,
  GoogleAuthProvider,
  reauthenticateWithPopup,
  reauthenticateWithCredential,
  EmailAuthProvider,
  deleteUser,
  signOut,
} from "https://www.gstatic.com/firebasejs/10.14.1/firebase-auth.js";
import {
  getFirestore,
  collection,
  doc,
  getDocs,
  limit,
  query,
  writeBatch,
  deleteDoc,
} from "https://www.gstatic.com/firebasejs/10.14.1/firebase-firestore.js";

// The four subcollections the app writes under users/{uid}. Firestore does not
// cascade a delete from the parent document, so each one is cleared first.
const SUBCOLLECTIONS = ["questions", "categories", "score_records", "private"];
const BATCH_SIZE = 400;

const CONFIG = window.RANDOM_RECALL_FIREBASE || {};
const IS_CONFIGURED = Boolean(CONFIG.apiKey && CONFIG.projectId && CONFIG.authDomain);

const TEXT = {
  en: {
    clearing: "Deleting your questions, topics and practice history…",
    account: "Deleting the sign-in account…",
    done: "Your account and data are deleted. You can close this page.",
    signInFailed: "That email and password do not match an account.",
    popupCancelled: "Sign-in was cancelled.",
    wrongMethod: "This account uses the other sign-in method. Try the other button.",
    tooMany: "Too many attempts. Wait a few minutes and try again.",
    denied: "The server refused the request. Use the email request below.",
    network: "The connection failed. Check your network and try again.",
    needsRecent: "For your safety the session expired. Sign in again, then delete.",
    notReady: "The form is not set up correctly. Use the email request below.",
    unknown: "Something went wrong. Use the email request below.",
  },
  id: {
    clearing: "Menghapus pertanyaan, topik, dan riwayat latihan…",
    account: "Menghapus akun masuk…",
    done: "Akun dan datamu sudah terhapus. Halaman ini boleh ditutup.",
    signInFailed: "Email dan kata sandi itu tidak cocok dengan akun mana pun.",
    popupCancelled: "Masuk dibatalkan.",
    wrongMethod: "Akun ini memakai cara masuk yang lain. Coba tombol yang satunya.",
    tooMany: "Terlalu banyak percobaan. Tunggu beberapa menit lalu coba lagi.",
    denied: "Server menolak permintaan. Pakai permintaan lewat email di bawah.",
    network: "Koneksi gagal. Periksa jaringan lalu coba lagi.",
    needsRecent: "Demi keamanan, sesi berakhir. Masuk lagi, lalu hapus.",
    notReady: "Formulirnya belum diatur dengan benar. Pakai permintaan lewat email di bawah.",
    unknown: "Ada yang gagal. Pakai permintaan lewat email di bawah.",
  },
};

function messageFor(lang, error) {
  const text = TEXT[lang] || TEXT.en;
  const code = error && error.code ? String(error.code) : "";
  if (code === "auth/wrong-password" || code === "auth/invalid-credential" || code === "auth/user-not-found" || code === "auth/invalid-login-credentials") return text.signInFailed;
  if (code === "auth/popup-closed-by-user" || code === "auth/cancelled-popup-request") return text.popupCancelled;
  if (code === "auth/account-exists-with-different-credential" || code === "auth/provider-already-linked") return text.wrongMethod;
  if (code === "auth/too-many-requests") return text.tooMany;
  if (code === "permission-denied") return text.denied;
  if (code === "auth/network-request-failed" || code === "unavailable") return text.network;
  if (code === "auth/requires-recent-login") return text.needsRecent;
  if (code === "auth/invalid-api-key" || code === "auth/api-key-not-valid" || code === "auth/operation-not-allowed" || code === "auth/configuration-not-found") return text.notReady;
  return text.unknown;
}

let app = null;
let auth = null;
let db = null;

if (IS_CONFIGURED) {
  app = initializeApp(CONFIG);
  auth = getAuth(app);
  db = getFirestore(app);
}

async function clearSubcollection(userRef, name) {
  const target = collection(userRef, name);
  for (;;) {
    const snapshot = await getDocs(query(target, limit(BATCH_SIZE)));
    if (snapshot.empty) return;
    const batch = writeBatch(db);
    snapshot.forEach((item) => batch.delete(item.ref));
    await batch.commit();
    if (snapshot.size < BATCH_SIZE) return;
  }
}

async function deleteEverything(user, password, lang, say) {
  const userRef = doc(db, "users", user.uid);
  const text = TEXT[lang] || TEXT.en;

  say(text.clearing);
  for (const name of SUBCOLLECTIONS) {
    await clearSubcollection(userRef, name);
  }
  await deleteDoc(userRef).catch(() => {
    /* A missing parent document is already the wanted state. */
  });

  say(text.account);
  const providers = user.providerData.map((item) => item.providerId);
  try {
    await deleteUser(user);
  } catch (error) {
    if (!error || error.code !== "auth/requires-recent-login") throw error;
    if (providers.includes("google.com")) {
      await reauthenticateWithPopup(user, new GoogleAuthProvider());
    } else if (password && user.email) {
      await reauthenticateWithCredential(user, EmailAuthProvider.credential(user.email, password));
    } else {
      throw error;
    }
    await deleteUser(user);
  }

  await signOut(auth);
}

function mount(root) {
  const lang = root.getAttribute("data-lang") || "en";
  const $ = (role) => root.querySelector(`[data-role="${role}"]`);
  const unconfigured = $("unconfigured");
  const form = $("form");
  const signedOut = $("signed-out");
  const signedIn = $("signed-in");
  const who = $("who");
  const status = $("status");
  const emailForm = $("email-form");
  const emailField = $("email");
  const passwordField = $("password");
  const confirmField = $("confirm");
  const deleteButton = $("delete");
  const googleButton = $("google");
  const cancelButton = $("cancel");
  const done = $("done");

  const say = (text) => {
    if (status) status.textContent = text;
  };

  if (!IS_CONFIGURED) {
    return;
  }

  if (unconfigured) unconfigured.hidden = true;
  if (form) form.hidden = false;

  onAuthStateChanged(auth, (user) => {
    if (!user) {
      if (signedOut) signedOut.hidden = false;
      if (signedIn) signedIn.hidden = true;
      if (who) who.textContent = "";
      if (confirmField) confirmField.value = "";
      if (deleteButton) deleteButton.disabled = true;
      return;
    }
    if (signedOut) signedOut.hidden = true;
    if (signedIn) signedIn.hidden = false;
    if (who) who.textContent = user.email || user.displayName || user.uid;
  });

  if (googleButton) {
    googleButton.addEventListener("click", async () => {
      say("");
      const provider = new GoogleAuthProvider();
      provider.setCustomParameters({ prompt: "select_account" });
      try {
        await signInWithPopup(auth, provider);
      } catch (error) {
        say(messageFor(lang, error));
      }
    });
  }

  if (emailForm) {
    emailForm.addEventListener("submit", async (event) => {
      event.preventDefault();
      say("");
      const email = (emailField && emailField.value ? emailField.value : "").trim();
      const password = passwordField && passwordField.value ? passwordField.value : "";
      if (!email || !password) return;
      try {
        await signInWithEmailAndPassword(auth, email, password);
        if (passwordField) passwordField.value = "";
      } catch (error) {
        say(messageFor(lang, error));
      }
    });
  }

  if (confirmField) {
    confirmField.addEventListener("input", () => {
      const value = confirmField.value.trim().toUpperCase();
      if (deleteButton) deleteButton.disabled = value !== "DELETE" && value !== "HAPUS";
    });
  }

  if (deleteButton) {
    deleteButton.addEventListener("click", async () => {
      const user = auth.currentUser;
      if (!user) return;
      const password = passwordField && passwordField.value ? passwordField.value : "";
      deleteButton.disabled = true;
      say(TEXT[lang].clearing);
      try {
        await deleteEverything(user, password, lang, say);
        if (signedIn) signedIn.hidden = true;
        if (signedOut) signedOut.hidden = true;
        if (done) done.hidden = false;
        say(TEXT[lang].done);
      } catch (error) {
        say(messageFor(lang, error));
        deleteButton.disabled = false;
      }
    });
  }

  if (cancelButton) {
    cancelButton.addEventListener("click", async () => {
      say("");
      try {
        await signOut(auth);
      } catch (error) {
        say(messageFor(lang, error));
      }
    });
  }
}

document.querySelectorAll("[data-delete-app]").forEach(mount);
