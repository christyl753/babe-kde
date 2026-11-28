package org.babe.toietmoi.data

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import androidx.compose.ui.graphics.Color

enum class AppIconStyle(
    val id: String,
    val label: String,
    val symbol: String,
    val aliasClassName: String,
    val accentColor: Color
) {
    HEART("heart", "Cœur Rose", "♡", "org.babe.toietmoi.LauncherHeart", Color(0xFFF2B8CC)),
    MOON("moon", "Lune Dorée", "☾", "org.babe.toietmoi.LauncherMoon", Color(0xFFE8C187)),
    STAR("star", "Étoile", "★", "org.babe.toietmoi.LauncherStar", Color(0xFFC5B4E3)),
    INFINITY("infinity", "Nous ∞", "∞", "org.babe.toietmoi.LauncherInfinity", Color(0xFFA3D9B8));

    companion object {
        fun fromId(id: String?): AppIconStyle = entries.firstOrNull { it.id == id } ?: HEART
    }
}

object AppIconManager {
    private const val PREF_NAME = "babe_kde_prefs"
    private const val KEY_ICON_STYLE = "app_icon_style"

    fun currentStyle(context: Context): AppIconStyle {
        val id = context.getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE)
            .getString(KEY_ICON_STYLE, AppIconStyle.HEART.id)
        return AppIconStyle.fromId(id)
    }

    /**
     * Bascule l'icône de l'application sur l'écran d'accueil Android via PackageManager.
     * L'icône sélectionnée est activée en premier pour éviter toute disparition du raccourci.
     */
    fun applyIconStyle(context: Context, style: AppIconStyle) {
        val pm = context.packageManager
        val pkg = context.packageName

        pm.setComponentEnabledSetting(
            ComponentName(pkg, style.aliasClassName),
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
            PackageManager.DONT_KILL_APP
        )

        AppIconStyle.entries.filter { it != style }.forEach { other ->
            pm.setComponentEnabledSetting(
                ComponentName(pkg, other.aliasClassName),
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                PackageManager.DONT_KILL_APP
            )
        }

        context.getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_ICON_STYLE, style.id)
            .apply()
    }
}
