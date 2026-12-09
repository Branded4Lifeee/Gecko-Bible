// Written by tool/make_widgets.py
package io.github.ghostkrampus.gecko_bible

/** Each widget layout by name, spelled out so that the build keeps them all. */
internal fun widgetLayout(kind: String, look: String, theme: String): Int =
    when ("${kind}_${look}_$theme") {
        "verse_art_dark" -> R.layout.gw_verse_art_dark
        "verse_art_light" -> R.layout.gw_verse_art_light
        "verse_art_sepia" -> R.layout.gw_verse_art_sepia
        "verse_art_system" -> R.layout.gw_verse_art_system
        "verse_page_dark" -> R.layout.gw_verse_page_dark
        "verse_page_light" -> R.layout.gw_verse_page_light
        "verse_page_sepia" -> R.layout.gw_verse_page_sepia
        "verse_page_system" -> R.layout.gw_verse_page_system
        "verse_words_dark" -> R.layout.gw_verse_words_dark
        "verse_words_light" -> R.layout.gw_verse_words_light
        "verse_words_sepia" -> R.layout.gw_verse_words_sepia
        "verse_words_system" -> R.layout.gw_verse_words_system
        "verse_engraving_dark" -> R.layout.gw_verse_engraving_dark
        "verse_engraving_light" -> R.layout.gw_verse_engraving_light
        "verse_engraving_sepia" -> R.layout.gw_verse_engraving_sepia
        "verse_engraving_system" -> R.layout.gw_verse_engraving_system
        "continue_art_dark" -> R.layout.gw_continue_art_dark
        "continue_art_light" -> R.layout.gw_continue_art_light
        "continue_art_sepia" -> R.layout.gw_continue_art_sepia
        "continue_art_system" -> R.layout.gw_continue_art_system
        "continue_page_dark" -> R.layout.gw_continue_page_dark
        "continue_page_light" -> R.layout.gw_continue_page_light
        "continue_page_sepia" -> R.layout.gw_continue_page_sepia
        "continue_page_system" -> R.layout.gw_continue_page_system
        "continue_words_dark" -> R.layout.gw_continue_words_dark
        "continue_words_light" -> R.layout.gw_continue_words_light
        "continue_words_sepia" -> R.layout.gw_continue_words_sepia
        "continue_words_system" -> R.layout.gw_continue_words_system
        "continue_engraving_dark" -> R.layout.gw_continue_engraving_dark
        "continue_engraving_light" -> R.layout.gw_continue_engraving_light
        "continue_engraving_sepia" -> R.layout.gw_continue_engraving_sepia
        "continue_engraving_system" -> R.layout.gw_continue_engraving_system
        "plan_art_dark" -> R.layout.gw_plan_art_dark
        "plan_art_light" -> R.layout.gw_plan_art_light
        "plan_art_sepia" -> R.layout.gw_plan_art_sepia
        "plan_art_system" -> R.layout.gw_plan_art_system
        "plan_page_dark" -> R.layout.gw_plan_page_dark
        "plan_page_light" -> R.layout.gw_plan_page_light
        "plan_page_sepia" -> R.layout.gw_plan_page_sepia
        "plan_page_system" -> R.layout.gw_plan_page_system
        "plan_words_dark" -> R.layout.gw_plan_words_dark
        "plan_words_light" -> R.layout.gw_plan_words_light
        "plan_words_sepia" -> R.layout.gw_plan_words_sepia
        "plan_words_system" -> R.layout.gw_plan_words_system
        "plan_engraving_dark" -> R.layout.gw_plan_engraving_dark
        "plan_engraving_light" -> R.layout.gw_plan_engraving_light
        "plan_engraving_sepia" -> R.layout.gw_plan_engraving_sepia
        "plan_engraving_system" -> R.layout.gw_plan_engraving_system
        "memory_art_dark" -> R.layout.gw_memory_art_dark
        "memory_art_light" -> R.layout.gw_memory_art_light
        "memory_art_sepia" -> R.layout.gw_memory_art_sepia
        "memory_art_system" -> R.layout.gw_memory_art_system
        "memory_page_dark" -> R.layout.gw_memory_page_dark
        "memory_page_light" -> R.layout.gw_memory_page_light
        "memory_page_sepia" -> R.layout.gw_memory_page_sepia
        "memory_page_system" -> R.layout.gw_memory_page_system
        "memory_words_dark" -> R.layout.gw_memory_words_dark
        "memory_words_light" -> R.layout.gw_memory_words_light
        "memory_words_sepia" -> R.layout.gw_memory_words_sepia
        "memory_words_system" -> R.layout.gw_memory_words_system
        "memory_engraving_dark" -> R.layout.gw_memory_engraving_dark
        "memory_engraving_light" -> R.layout.gw_memory_engraving_light
        "memory_engraving_sepia" -> R.layout.gw_memory_engraving_sepia
        "memory_engraving_system" -> R.layout.gw_memory_engraving_system
        else -> when (kind) {
            "continue" -> R.layout.gw_continue_art_dark
            "plan" -> R.layout.gw_plan_art_dark
            else -> R.layout.gw_verse_art_dark
        }
    }
