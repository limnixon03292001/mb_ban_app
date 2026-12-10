# Premium setup: RevenueCat and Firebase

The app code for Premium and parent accounts is in place. It needs keys from two free
services, which go in `keys.json` in the project folder. That file is ignored by git,
and `keys.example.json` shows its shape.

Without keys:
- debug builds unlock everything, and Settings › Premium says so;
- release builds stay on the free version.

## 1. RevenueCat (Test Store first, no Google Play needed)

1. Create an account at https://app.revenuecat.com and a new **project**.
2. **Product catalog › Products**: the project already has a **Test Store**. Add two
   products there:
   - `premium_monthly`: subscription, 1 month, e.g. $3.99, with a 3-day free trial if
     offered;
   - `premium_annual`: subscription, 1 year, e.g. $24.99, with a 3-day free trial.
3. **Product catalog › Entitlements**: create `premium` and attach both products.
4. **Product catalog › Offerings**: create `default`, make it **current**, and add two
   packages: **Monthly** → `premium_monthly`, **Annual** → `premium_annual`.
5. **Project settings › General › Restore behavior**: choose **"Keep with original App
   User ID"**. Premium belongs to the parent's account and must not move to whoever
   restores it.
6. **Apps & providers › Test Store › API key** (starts with `test_`): send it to me, or
   put it in `keys.json` as `REVENUECAT_ANDROID_KEY`.

The Test Store key is for testing only. It must never be in a build for Google Play.
Real Google Play purchases come later, once the package name and the Google Play
developer account exist.

## 2. Firebase (parent accounts)

Parents sign in with an **email and password** (Firebase Authentication), not with
Google. On Android, Google sign-in adds the parent's Google account, and so their
Gmail, to the child's phone, where the child could read the PIN reset code.

1. Go to https://console.firebase.google.com and choose **Add project**. Google
   Analytics isn't needed.
2. **Add app › Android**, package name `com.example.app_1_ban_app` (for now; it changes
   with the final package name). Copy the values from **google-services.json** into
   `keys.json`. The file itself doesn't go into the app.
3. **Build › Authentication › Sign-in method › Email/Password**: **Enable** (the first
   switch only, not "Email link"), then **Save**.
4. Optional: **Authentication › Templates**. Set the sender name and the app name used
   in the confirmation and password reset emails, e.g. "App Blocker".
5. Accounts made earlier with Google sign-in: delete them under **Authentication ›
   Users**. An email can't have both a Google and a password account.

Firebase sends the confirmation and password reset emails itself, for free. They come
from `noreply@<project>.firebaseapp.com` and may land in spam while testing.

## Running with the keys

- VS Code: Run or F5. `.vscode/settings.json` passes `keys.json` automatically.
- Terminal: `flutter run --dart-define-from-file=keys.json`, or
  `flutter build apk --debug --dart-define-from-file=keys.json` for the phone.

## 3. Firestore (the free trial)

The 3-day free trial is the app's own: no payment method, nothing charged when it
ends, once per account email. Firestore keeps one record per account with the server
time the trial started.

1. Firebase console › **Build › Firestore Database › Create database**:
   - location **asia-southeast1 (Singapore)**;
   - **production mode**.
2. **Firestore › Rules**: replace everything with the rules below, then **Publish**.

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Free trials: one per account email. The document ID is the email.
    match /trials/{email} {
      allow read: if request.auth != null
        && request.auth.token.email_verified == true
        && request.auth.token.email.lower() == email;
      // Created once, with the server's time (the phone's clock can't move it).
      allow create: if request.auth != null
        && request.auth.token.email_verified == true
        && request.auth.token.email.lower() == email
        && request.resource.data.keys().hasOnly(['startedAt'])
        && request.resource.data.startedAt == request.time;
      // Never changed or deleted, so a trial can't be started again.
      allow update, delete: if false;
    }
  }
}
```

3. RevenueCat Test Store (and later Google Play): the products must have **no free
   trial** (Free trial period: None), or a parent could get two trials.

**Testing a short trial (debug builds only):** add `"TRIAL_MINUTES": "3"` to
`keys.json` and rebuild. Trials then last 3 minutes. Remove it afterwards. Release
builds always use 3 days. To try the trial again with the same account,
delete its document under **Firestore › trials**.
