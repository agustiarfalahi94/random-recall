/*
 * Random Recall — Firebase web client settings for the delete-account page.
 *
 * These values are public. They identify the project to the browser, and they
 * grant nothing on their own: the Firestore rules and the sign-in still decide
 * what the page may touch.
 *
 * Where to get them, one time only:
 *   1. Open https://console.firebase.google.com/project/random-recall-app/settings/general
 *   2. Scroll to "Your apps" and click the web icon (</>) to add a Web app.
 *   3. Name it "delete-account-page". Do not tick Firebase Hosting.
 *   4. Copy `apiKey`, `authDomain`, `projectId` and `appId` from the snippet
 *      into the four empty values below.
 *
 * While apiKey is empty the page hides the form and says the form is not on
 * yet. The email route still works, so the page stays compliant.
 */

window.RANDOM_RECALL_FIREBASE = {
  apiKey: "",
  authDomain: "random-recall-app.firebaseapp.com",
  projectId: "random-recall-app",
  appId: "",
};
