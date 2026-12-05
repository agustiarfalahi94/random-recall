/*
 * Random Recall — Firebase web client settings for the delete-account page.
 *
 * These values are public. They identify the project to the browser, and they
 * grant nothing on their own: the Firestore rules and the sign-in still decide
 * what the page may touch.
 *
 * This is the "delete-account-page" Web app in project `random-recall-app`.
 * Its identifier is 1:737631418905:web:a01175c2c8c7809981c888. Print the values
 * again with:
 *
 *   firebase apps:sdkconfig WEB 1:737631418905:web:a01175c2c8c7809981c888
 *
 * While apiKey is empty the page hides the form and says the form is not on
 * yet. The email route still works, so the page stays compliant.
 */

window.RANDOM_RECALL_FIREBASE = {
  apiKey: "AIzaSyA_55KbQTLkfVtty58hNBYALvn6u-046R0",
  authDomain: "random-recall-app.firebaseapp.com",
  projectId: "random-recall-app",
  appId: "1:737631418905:web:a01175c2c8c7809981c888",
};
