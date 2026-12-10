package com.example.app_1_ban_app.blocking

/**
 * Why the block screen is shown; decides its texts. [titleTemplate]'s "%s" is the
 * app's name; [detailTemplate]'s "%s" is "game" or "app". Rules can replace the detail
 * with specifics such as the allowed times. Child-facing reasons ([isForChild]) also
 * show a random encouraging quote and let a parent open the app with the PIN.
 *
 * Titles avoid apostrophes: the heading font spaces them oddly at large sizes.
 */
enum class BlockReason(
    private val titleTemplate: String,
    private val detailTemplate: String?,
    val isForChild: Boolean = true,
) {
    BLOCKED_APP(
        titleTemplate = "%s is closed for now.",
        detailTemplate = "A parent has set this %s to stay closed on this phone. " +
            "If you think it should be open, ask them.",
    ),

    /** Outside the app's allowed days or hours. Rules replace the detail with them. */
    SCHEDULE(
        titleTemplate = "%s is closed right now.",
        detailTemplate = "A parent has set the times this %s can be used.",
    ),

    /** The app's daily time limit is used up. */
    TIME_LIMIT(
        titleTemplate = "Time is up for %s today.",
        detailTemplate = "Today’s time for this %s is used up.",
    ),

    /** The app has a daily limit, but without Usage access it cannot be measured. */
    NO_USAGE_ACCESS(
        titleTemplate = "%s is closed for now.",
        detailTemplate = "Its time can’t be measured because Usage access is off. Ask a " +
            "parent to switch it on in the app’s Settings › Phone permissions.",
    ),
    STRICT_MODE(
        titleTemplate = "Locked by Strict mode.",
        detailTemplate = "Settings, app stores and uninstalling are locked while Strict " +
            "mode is on. Ask a parent to unlock it.",
        isForChild = false,
    ),
    ;

    fun title(appLabel: String): String = titleTemplate.format(appLabel)

    /** [noun] is what the blocked app is called in the text: "game" or "app". */
    fun detail(noun: String): String? = detailTemplate?.format(noun)
}
