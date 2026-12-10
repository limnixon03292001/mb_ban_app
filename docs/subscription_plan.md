# Subscription system: research and proposed plan

Status: **approved 10 Dec 2026, in progress.** Setup steps: [premium_setup.md](premium_setup.md).

Decisions (10 Dec 2026):
- **Premium:** more than 2 apps, set times, and daily limits (the whole rule editor).
- **Trial:** the **app's own 3-day trial** (option B, changed 10 Dec 2026): no payment method, nothing charged when it ends, once per account email (recorded in Firestore), and it ends by the phone's clock, so also offline. The store products have no trial offer.
- **When Premium ends:** nothing is unblocked, and times and limits pause.
- **Prices:** about $3.99 a month and $24.99 a year.
- **Login:** **email and password** (Firebase Auth; changed 11 Dec 2026 from Google sign-in,
  which put the parent's Gmail on the child's phone). The email must be confirmed. It is
  required to start a trial, subscribe or turn on Strict mode, so one subscription works
  on all of a parent's phones. Not needed for the free version. RevenueCat restore behavior: *Keep with original App User ID*.
- **Later** (reminders saved):
  - final package name;
  - Google Play developer account;
  - privacy policy and account-deletion page;
  - a limit on how many phones can share one login.

The research below is unchanged; section 4 assumed no login at launch, and that has been
replaced by the login decision above.
Researched December 2026 against RevenueCat, Google Play and Android documentation
(sources at the end).

## 1. Summary of the recommendation

| Question | Recommendation |
|---|---|
| Subscription management | **RevenueCat** (`purchases_flutter`) on top of Google Play Billing, later StoreKit on iOS |
| Products | One Google Play subscription **"Premium"** with two base plans: **monthly** and **annual** |
| Free trial | A **3-day free-trial offer in Google Play** on both plans, for new subscribers only |
| Accounts | **No login at launch.** Anonymous RevenueCat users plus "Restore purchases" |
| Backend / database | **None.** RevenueCat validates purchases and keeps the subscription status |
| Paywall | **Our own Flutter paywall** in the Plain Talk design, using prices from RevenueCat |
| When premium ends | **Nothing gets unblocked.** Premium settings pause until the parent subscribes again or changes them |
| Cost at launch | **$0 fixed** (plus Google Play's one-time $25). RevenueCat is free under $2,500/month revenue |

## 2. Free vs Premium

| | Free | Premium (and trial) |
|---|---|---|
| Blocked apps | Up to **2** | Unlimited |
| Set times and daily time limits per app | – | Yes |
| Parent PIN, Strict mode, block screen, warnings | Yes | Yes |
| Opening a game for a while with the PIN | Yes | Yes |

Strict mode and the PIN stay free on purpose. They are what makes the protection
trustworthy, and a parent who trusts the free version is more likely to pay.

**To confirm:** whether "Only at set times" (schedules) is Premium too, or only daily time
limits. This plan assumes the whole rule editor is Premium; everything except "Always
blocked" needs Premium.

## 3. Subscription management: RevenueCat

### How it works
1. The products live in Google Play Console (later also App Store Connect).
2. RevenueCat connects to Google Play with a service account. Google's real-time developer
   notifications keep it up to date on renewals, cancellations and refunds.
3. In RevenueCat, both plans grant one **entitlement**, `premium`, and are grouped into an
   **offering** that the app shows.
4. The app uses `purchases_flutter`:
   - `Purchases.configure(apiKey)` at start;
   - `getOfferings()` for the plans and localized prices;
   - `purchasePackage()` to buy;
   - `customerInfo.entitlements.active['premium']` to check status;
   - `addCustomerInfoUpdateListener` for changes;
   - `restorePurchases()` for restoring.
5. RevenueCat checks every purchase with Google's servers. The app never decides on its
   own whether a purchase is valid.

### Benefits
- No backend needed for receipt validation, renewals, grace periods or refunds.
- One API for Android and iOS. Adding iOS later is mostly App Store Connect setup.
- Status is cached on the device, so it works offline. An active entitlement stays active
  for up to 3 days offline.
- Free dashboard with trials, conversions, churn and revenue.
- Optional later: remotely configured paywalls and price experiments.

### Costs and limitations
- **Free** up to $2,500 monthly tracked revenue. Above that, **1% of tracked revenue**
  (measured before the store's cut).
- On Android there is no client-side "is this user eligible for the trial?" check. Google
  only offers the trial to users who are eligible, so the paywall decides from what Google
  returns: if a free-trial phase is offered, show "Start 3-day free trial"; otherwise show
  "Subscribe".
- Status updates can lag by minutes, or by hours in edge cases. Never take premium away
  because of one empty result around a renewal.
- Another dependency, but a widely used one. If RevenueCat were unavailable, the cached
  status keeps working.

Alternative considered: the official `in_app_purchase` plugin without RevenueCat. It's
free, but safe validation of purchases and renewals then needs **our own server**. That's
more work and more cost than RevenueCat's free tier.

## 4. Accounts: start anonymous

**Recommendation: no sign-up at launch.**

RevenueCat gives each install an anonymous ID. The subscription itself belongs to the
**Google account** that bought it, so:

| Situation | What happens without accounts |
|---|---|
| Reinstall on the same phone | The app restores the purchase from the Google account, via "Restore purchases" or automatically at start |
| New phone, same Google account | Same: Restore purchases |
| Parent forgets a password | Not possible: there is no password |
| Two children's phones | Each phone uses its own Google account, so **each needs its own subscription** (limitation) |

RevenueCat's default restore behavior ("transfer to new App User ID") is designed for
apps without login.

**When to add accounts:** when "one subscription for all my children's phones" becomes
important. Add an optional **"Sign in with Google"** (Firebase Auth, free) and call
`Purchases.logIn(userId)`. The anonymous purchase then merges into the account. Nothing
built now needs to be redone. Email/password is not recommended: it brings password
resets and support burden for little gain.

**Important for this app:** it runs on the **child's phone**. The subscription is bought
with whatever Google account is signed in on that phone.
- If that is a child's supervised account (Family Link), Google asks the parent to approve
  the purchase. This works, and it's good to explain it on the paywall.
- The paywall must only ever appear from parent actions (see section 6), never on the
  block screen.

## 5. Backend: not needed

RevenueCat holds the subscription state; the phone holds the settings (as now). A backend
only becomes useful for:
- shared subscriptions across devices (accounts: Firebase Auth is enough, still no
  database);
- server-side features, such as a weekly report email or settings managed from the
  parent's phone. That would be a separate, larger project.

## 6. Paywall

### Where parents see it (only from parent actions)
1. **Choosing a 3rd app**, in setup or in "Choose apps". Up to 2 apps can be ticked. The
   3rd opens the paywall: "Block more than 2 apps with Premium".
2. **Choosing set times or a time limit** in the rule editor. Those cards show a small
   "Premium" badge, and tapping one opens the paywall.
3. **End of setup:** one soft, skippable offer: "Try every feature free for 3 days".
4. **Settings › Premium:** always there. Shows the status, plan and renewal date, with
   *Manage subscription* (opens Google Play) and *Restore purchases*.

It is never shown on the block screen, or when the app opens.

### Layout (Plain Talk style)
- **Headline:** "Protect every game, the way your family wants".
- **Three benefit lines:**
  - Block as many games as you need.
  - Set play times and daily limits for each game.
  - Warnings before a game closes.
- **Plan picker**, two large cards:
  - **Annual**, preselected, with a "Save 40%" badge and the per-month price
    ("₱X a year, about ₱Y a month");
  - **Monthly**.
- **Main button:** "Start 3-day free trial", or "Subscribe" if no trial is offered.
- **Required wording directly under the button** (Google Play policy): "Free for 3 days,
  then ₱X a year. Renews automatically. Cancel any time in Google Play before [date] and
  you won't be charged."
- **Small links:** Restore purchases · Terms · Privacy.
- **A clear "Not now" / ✕.** Google flags paywalls without a visible way to close them.

### Free trial: two options

**A. A Google Play free trial (recommended).**
- How it works:
  - the parent picks a plan and confirms in Google Play (a payment method is needed);
  - nothing is charged for 3 days;
  - it then renews as a paid plan unless they cancel.
- Strengths:
  - Google allows one trial per Google account, so reinstalling can't reset it;
  - no backend is needed;
  - it is the standard model, and Google sends a reminder before it charges.
- Cancelling during the trial keeps Premium until the 3 days end, then the app goes back
  to Free.

**B. An app-managed trial without payment details.**
- Friendlier, but **without a backend it can be reset** by clearing the app's data or
  reinstalling.
- Making it reliable needs accounts and a server.
- Not recommended for now.

Option A matches "back to free unless they subscribe" for anyone who cancels. Anyone who
doesn't cancel becomes a subscriber, which is how store trials work.

### Price ideas
- Monthly around **$2.99–3.99** and annual around **$19.99–24.99**, so annual saves about
  40–50%.
- Google Play converts prices to local currencies, and can be adjusted per country.
- Please decide final prices per market.

## 7. Subscription states and enforcement

| State (from RevenueCat) | Premium in the app? | What the parent sees |
|---|---|---|
| Trial | Yes | Settings › Premium: "Free trial until 12 Dec" |
| Active, renewing | Yes | "Renews on …" |
| Cancelled, still paid up | Yes, until the end date | "Ends on …"; offer to resubscribe |
| Payment problem (grace period) | **Yes** | Banner: "Payment didn't go through. Update it in Google Play." |
| Account hold / expired | No | Free tier (below) |
| Refunded / revoked | No | Free tier |
| Subscribes again | Yes | Paused settings come back as they were |

### When Premium ends: nothing gets unblocked

For a parental-control app, ending Premium must never give the child more access by
surprise. Recommendation:

1. **Every app that is blocked stays blocked**, even if there are more than 2. Home shows:
   "Premium has ended. Your 5 blocked apps stay blocked. To change the list, keep 2 or
   subscribe."
   - The parent can still **unblock** apps.
   - They can't block a new one until they are at 2 or fewer.
2. **Set times and time limits pause** and those apps become **always blocked**. That's
   stricter, so it's safe. Example: "Roblox's time limit is paused, so Roblox is always
   blocked now."
   - The settings are **kept**, so subscribing again brings them back in one step.
   - The parent can also unblock the game.
3. Strict mode, the PIN and everything else keep working.

(Alternative: keep time limits running but locked. That's more generous, but then a trial
quietly gives a permanent free time limit, which removes the reason to subscribe.)

### Where it is enforced
- **Flutter:**
  - a `SubscriptionController` reads RevenueCat and listens for changes;
  - the app checks at start and whenever it returns to the front.
- **Native (the part that blocks):**
  - Flutter tells it the current state, e.g. `setPremium(active, expiresAt)` stored in
    `BlockingConfigStore`, like Strict mode today;
  - the rule evaluator treats rules as "always blocked" when Premium is off;
  - the channel handler refuses a 3rd app on Free, as it already refuses changes in
    Strict mode.
- **Limitation of no backend:** the native side only learns that Premium ended the next
  time the app is opened (or a later background check runs). Until then the parent's
  settings stay as they were. This favours paying parents (a renewal is never mistaken
  for an expiry), and the gap closes as soon as the parent opens the app.
  - A later improvement: a daily background check with WorkManager.

## 8. Complete user flow

1. **Install:** introduction → setup (permissions → choose games → PIN).
2. **Choosing games:** ticking a 3rd game opens the paywall.
   - "Not now" keeps 2 and continues.
   - "Start 3-day free trial" → Google Play confirms → back with Premium → all chosen
     games are blocked.
3. **End of setup** (if not subscribed): a soft offer, which can be skipped.
4. **During the trial:** everything is unlocked. Settings › Premium shows when the trial
   ends. Google reminds the parent before charging.
5. **Day 3:**
   - not cancelled → the first payment, and Premium continues;
   - cancelled → Free (section 7).
6. **Renewal:** automatic each month or year. Nothing to do.
7. **Payment fails:** grace period, Premium continues, banner with a link to Google Play.
   If it stays unpaid → account hold → Free.
8. **Cancel:** via Settings › Premium › Manage subscription (Google Play). Premium lasts
   until the end of the paid period.
9. **Expiry:** Free; nothing is unblocked; time settings pause.
10. **Subscribing again:** everything paused comes back.
11. **Reinstall or new phone:** sign in to the same Google account → Restore purchases.

## 9. Before any of this can go live

1. **Package name:** `com.example.app_1_ban_app` **can't be published**; Google Play rejects
   `com.example`. Choose a permanent name (e.g. `com.yourname.kidsguard`) before the first
   upload. It can never change afterwards.
2. **Google Play developer account** ($25 one-time) and a payments profile.
3. **Release signing key** (upload key) and app signing by Google Play.
4. **An internal testing track:** billing only works with a build that Google Play knows
   about. Sideloaded APKs shared with friends can't buy.
5. **Privacy policy URL** and the Data safety form.
6. **AccessibilityService declaration** in Play Console. This app is not an "accessibility
   tool", so it needs:
   - the declaration;
   - a prominent in-app disclosure and consent (setup already explains it);
   - usually a short video.

   Google's policy allows parental-control apps to use this when a parent sets it up.
   This is needed for release whether or not there are subscriptions.

## 10. Costs

| Item | Cost |
|---|---|
| Google Play developer account | $25 once |
| Google Play service fee on subscriptions | **10%** under Google's new fee model, already live in the US, UK, EEA, Australia and Japan. Other countries move to it by September 2027; until then it is 15% there |
| RevenueCat | Free under $2,500/month; then 1% of tracked revenue |
| Backend / database | $0 (none) |
| Later, iOS | Apple Developer $99/year; 15% fee in the Small Business Program |
| Later, accounts | Firebase Auth: free for this scale |

Example: 200 annual subscribers at $24.99 is about $415/month on average. That costs $0
for RevenueCat, and Google keeps about 10–15%.

## 11. Implementation roadmap

**Phase 0: decisions and store setup (no code)**
1. Approve this plan; confirm what is Premium (section 2), the trial type (6) and what
   happens when Premium ends (7).
2. Choose the package name and prices.
3. Play Console:
   - create the app and an internal testing track;
   - create the subscription `premium` with base plans `monthly` and `annual`;
   - add a 3-day free-trial offer to each, for new customers only;
   - keep the grace period on;
   - add license testers.
4. RevenueCat:
   - create the project;
   - add the Play app with service-account credentials;
   - turn on real-time notifications;
   - set up the entitlement `premium` and the offering `default` (monthly + annual).

**Phase 1: subscription core**
1. Change the applicationId; add `purchases_flutter`.
2. Add `lib/features/subscription/`:
   - a repository that wraps RevenueCat;
   - a `SubscriptionController` with states like free, trial, active, cancelled and
     billing issue;
   - it is added to `AppDependencies`.
3. Native: store the Premium state, have the rule evaluator and the "max 2 apps" check
   respect it, and add tests.

**Phase 2: paywall and entry points**
1. A Plain Talk paywall screen: plans, trial wording, restore, terms, close.
2. Limits in setup and Choose apps; "Premium" badges in the rule editor.
3. Settings › Premium (status, manage, restore); soft offer at the end of setup.

**Phase 3: lifecycle**
1. What happens when Premium ends (section 7), with clear Home messages.
2. A banner for payment problems; settings come back on resubscribe.
3. Status checks when the app starts or returns to the front; optional daily background
   check.

**Phase 4: testing**
1. Widget tests with a fake subscription repository: every state, the 3-app limit, the
   rule editor locks, and ending Premium.
2. Real Google Play test purchases with license testers. Test plans run fast:
   - a 3-minute trial;
   - a monthly plan renews every 5 minutes, an annual one every 30;
   - a 5-minute grace period.

   Test buying, cancelling, renewing, failed payments, expiry, restore after reinstall,
   and a Family Link purchase approval.

**Phase 5: release**
1. Store listing, the Data safety form, the accessibility declaration, and the policy
   wording on the paywall.
2. Release to a closed test, then production.

**Later:**
- iOS: RevenueCat + App Store products, plus the Family Controls entitlement;
- optional Google sign-in for one subscription across several phones;
- price experiments.

## Sources

- RevenueCat pricing: https://www.revenuecat.com/pricing
- RevenueCat, Identifying customers: https://www.revenuecat.com/docs/customers/identifying-customers
- RevenueCat, Restore behavior: https://www.revenuecat.com/docs/projects/restore-behavior
- RevenueCat, Restoring purchases: https://www.revenuecat.com/docs/getting-started/restoring-purchases
- RevenueCat, Getting subscription status: https://www.revenuecat.com/docs/customers/customer-info
- RevenueCat, Caching: https://www.revenuecat.com/docs/test-and-launch/debugging/caching
- RevenueCat, Free trials & offers: https://www.revenuecat.com/docs/subscription-guidance/subscription-offers
- RevenueCat Flutter installation: https://www.revenuecat.com/docs/getting-started/installation/flutter
- purchases_flutter: https://pub.dev/packages/purchases_flutter
- purchases_ui_flutter: https://pub.dev/packages/purchases_ui_flutter
- Google Play, About subscriptions: https://developer.android.com/google/play/billing/subscriptions
- Google Play, Subscription lifecycle: https://developer.android.com/google/play/billing/lifecycle/subscriptions
- Google Play, Testing billing: https://developer.android.com/google/play/billing/test
- Play Console, Understanding subscriptions: https://support.google.com/googleplay/android-developer/answer/12154973
- Play Console, Create and manage subscriptions: https://support.google.com/googleplay/android-developer/answer/140504
- Play policy, Subscriptions: https://support.google.com/googleplay/android-developer/answer/9900533
- Play Developer Program Policy: https://support.google.com/googleplay/android-developer/answer/17190352
- Play service fees: https://support.google.com/googleplay/android-developer/answer/16954621
- Google's new fee model announcement: https://android-developers.googleblog.com/2026/03/a-new-era-for-choice-and-openness.html
- Use of the AccessibilityService API: https://support.google.com/googleplay/android-developer/answer/10964491
