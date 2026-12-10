package com.example.app_1_ban_app.blocking

import android.content.Context
import android.util.Log
import com.example.app_1_ban_app.R
import kotlin.random.Random

/**
 * Encouraging lines for the block screen, from res/raw/break_quotes.txt (one per
 * line; "#" lines are comments). Bundled rather than fetched, so the block screen
 * appears instantly, works offline and needs no internet permission.
 */
class BreakQuotes(private val context: Context) {

    private val quotes: List<String> by lazy {
        try {
            context.resources.openRawResource(R.raw.break_quotes).bufferedReader().useLines { lines ->
                lines.map { it.trim() }.filter { it.isNotEmpty() && !it.startsWith("#") }.toList()
            }
        } catch (e: Exception) {
            Log.e(TAG, "Could not read the quotes", e)
            emptyList()
        }
    }

    private var lastIndex = -1

    /** A random quote, never the same one twice in a row; null if none could be read. */
    fun next(): String? {
        if (quotes.isEmpty()) return null
        var index = Random.nextInt(quotes.size)
        if (quotes.size > 1 && index == lastIndex) index = (index + 1) % quotes.size
        lastIndex = index
        return quotes[index]
    }

    private companion object {
        const val TAG = "BreakQuotes"
    }
}
