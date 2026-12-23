package app.lifespark.mtg.wear

import android.content.Context
import android.content.SharedPreferences
import android.content.res.Configuration
import java.util.Locale

internal object WearPrefs {
    const val LOCALE_SYSTEM = "system"
    const val THEME_SLATE = "slate"
    const val THEME_VIOLET = "violet"
    const val THEME_CRIMSON = "crimson"
    const val BACKGROUND_PLAIN = "plain"
    const val BACKGROUND_COMMANDER = "commander"
    const val BACKGROUND_BLOOD = "blood"

    val locales = listOf(LOCALE_SYSTEM, "en", "es", "pt_BR", "fr", "de", "ja")
    val themes = listOf(THEME_SLATE, THEME_VIOLET, THEME_CRIMSON)
    val backgrounds = listOf(BACKGROUND_PLAIN, BACKGROUND_COMMANDER, BACKGROUND_BLOOD)

    fun store(context: Context): SharedPreferences =
        context.getSharedPreferences("standalone", Context.MODE_PRIVATE)

    fun locale(context: Context) = store(context).getString("locale", LOCALE_SYSTEM) ?: LOCALE_SYSTEM
    fun theme(context: Context) = store(context).getString("theme", THEME_SLATE) ?: THEME_SLATE
    fun background(context: Context) = store(context).getString("background", BACKGROUND_PLAIN) ?: BACKGROUND_PLAIN

    fun cycle(values: List<String>, current: String) =
        values[(values.indexOf(current).let { if (it < 0) 0 else it } + 1) % values.size]

    fun wrap(base: Context): Context {
        val code = locale(base)
        if (code == LOCALE_SYSTEM) return base
        val locale = if (code == "pt_BR") Locale.forLanguageTag("pt-BR") else Locale.forLanguageTag(code)
        val config = Configuration(base.resources.configuration)
        config.setLocale(locale)
        return base.createConfigurationContext(config)
    }
}

internal data class WearTheme(
    val bg: Int,
    val ambientBg: Int,
    val surface: Int,
    val border: Int,
    val ringTrack: Int,
    val accent: Int,
    val emphasis: Int,
    val danger: Int,
    val text: Int,
    val blood: Int,
    val bloodSurface: Int,
    val bloodBubble: Int,
) {
    companion object {
        fun of(id: String) = when (id) {
            WearPrefs.THEME_VIOLET -> WearTheme(
                bg = 0xff12121A.toInt(),
                ambientBg = 0xff0C0C12.toInt(),
                surface = 0xff1E1E2A.toInt(),
                border = 0xff3D3D4C.toInt(),
                ringTrack = 0xff2D2D3A.toInt(),
                accent = 0xff9B6DFF.toInt(),
                emphasis = 0xffC4A8FF.toInt(),
                danger = 0xffF87171.toInt(),
                text = 0xffFFFFFF.toInt(),
                blood = 0xff3A2470.toInt(),
                bloodSurface = 0xff9B6DFF.toInt(),
                bloodBubble = 0xffC4A8FF.toInt(),
            )
            WearPrefs.THEME_CRIMSON -> WearTheme(
                bg = 0xff0E0E0E.toInt(),
                ambientBg = 0xff080808.toInt(),
                surface = 0xff1A1A1A.toInt(),
                border = 0xff2E2E2E.toInt(),
                ringTrack = 0xff242424.toInt(),
                accent = 0xffD41414.toInt(),
                emphasis = 0xffFCA5A5.toInt(),
                danger = 0xffF87171.toInt(),
                text = 0xffEDEDED.toInt(),
                blood = 0xff6B1218.toInt(),
                bloodSurface = 0xffD41414.toInt(),
                bloodBubble = 0xffFCA5A5.toInt(),
            )
            else -> WearTheme(
                bg = 0xff0F1419.toInt(),
                ambientBg = 0xff0A0E12.toInt(),
                surface = 0xff1C222B.toInt(),
                border = 0xff3A424E.toInt(),
                ringTrack = 0xff2A3140.toInt(),
                accent = 0xff60A5FA.toInt(),
                emphasis = 0xff93C5FD.toInt(),
                danger = 0xffF87171.toInt(),
                text = 0xffF8FAFC.toInt(),
                blood = 0xff1A3F6E.toInt(),
                bloodSurface = 0xff60A5FA.toInt(),
                bloodBubble = 0xff93C5FD.toInt(),
            )
        }
    }
}
