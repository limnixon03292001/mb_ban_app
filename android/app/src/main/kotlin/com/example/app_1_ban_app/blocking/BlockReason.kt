package com.example.app_1_ban_app.blocking

/** Why the overlay is shown; decides the text on the blocked screen. */
enum class BlockReason(val title: String, val message: String) {
    BLOCKED_APP(
        title = "App blocked",
        message = "This application is currently blocked.",
    ),

    /** Outside the app's allowed days or hours. The message names them. */
    SCHEDULE(
        title = "Not allowed right now",
        message = "This application can't be used at this time.",
    ),

    /** The app's daily time limit is used up. */
    TIME_LIMIT(
        title = "Time's up for today",
        message = "Today's time limit for this application is used up.",
    ),

    /** The app has a daily limit, but without Usage access it cannot be measured. */
    NO_USAGE_ACCESS(
        title = "App blocked",
        message = "This app has a daily time limit, but its screen time can't be measured " +
            "because Usage access is off. Ask a parent to turn it on in App Blocker > " +
            "Permissions.",
    ),
    STRICT_MODE(
        title = "Locked by Strict mode",
        message = "Settings, app stores and uninstalling are locked while Strict mode " +
            "is on. Ask a parent to unlock it in App Blocker.",
    ),
}
