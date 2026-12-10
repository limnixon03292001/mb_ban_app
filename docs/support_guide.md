# Support guide

What to do when a parent writes in, using only the dashboards we already have:
Firebase (accounts, trials) and RevenueCat (Premium).

## Locked out: forgot the parent PIN

The app solves this itself. On the child's phone: **Settings › Parent PIN › Forgot
PIN?**

1. **Knows the account password:** they type it (or sign in), then choose a new PIN.
2. **Forgot the password too:** **Forgot password?** emails a reset link to the
   account. They choose a new password, sign in, and choose a new PIN.
   **Deleted that account?** The PIN belongs to the email address: they create a new
   account with the same email, confirm it, and choose a new PIN. (While Strict mode is
   on, the app doesn't let the account be deleted.)
3. **Can't get into that email either:** there's no way back in through the app. You
   can't unlock a phone remotely. Tell them about **safe mode**:
   - Restart the phone in safe mode. How depends on the phone; usually hold the power
     button, then press and hold **Power off** until "Safe mode" appears.
   - Safe mode turns off downloaded apps, including this one. Uninstall it in
     **Settings › Apps**, restart normally, and install it again.
   - The PIN and all settings are gone afterwards. Premium belongs to the account, so
     it only comes back if they can sign in to it again.
   - Last resort: a factory reset.

Strict mode stays on during 1 and 2; only the PIN changes.

## Premium

- **Paid but Premium isn't on:** ask them to tap **Restore purchases** while signed in
  to the same account. Then check the customer in **RevenueCat › Customers**. Search
  by the app user ID, which is the Firebase user UID from **Authentication › Users**.
- **Give Premium for free** (goodwill, a problem on our side): RevenueCat › the customer
  › **Grant promotional entitlement** › `ban_app_pro`, for a period you choose.
- **Refunds and cancelling:** they cancel in Google Play (Settings › Premium › Manage
  subscription). Refunds go through Google Play, not the app.

## Free trial

- One trial per account email, stored in **Firestore › trials** (document ID = the
  email).
- **Give a trial again:** delete their document. The next "Start 3-day free trial"
  starts a new one.

## Accounts

Under **Firebase › Authentication › Users**:
- **Can't sign in:** they use **Forgot password?** in the app. You can't see or set
  passwords.
- **Email not confirmed:** they tap **Send the link again** in the app and check spam.
- **Disable** an account (abuse) or **Delete** one (they asked). Deleting doesn't
  cancel a Google Play subscription; they must cancel it in Google Play.
