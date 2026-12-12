package ru.mesh.expressive.ui.theme

import androidx.compose.material3.ColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import platform.UIKit.UIApplication
import platform.UIKit.UIDevice
import platform.UIKit.UIScreen
import platform.UIKit.UIUserInterfaceStyle
import platform.UIKit.UIWindow
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalWindowInfo

actual fun extractWallpaperSeedColor(path: String?): Color? = null

@Composable
actual fun platformDynamicColorScheme(darkTheme: Boolean): ColorScheme? = null

@Composable
actual fun ApplyPlatformSystemBars(darkTheme: Boolean) {
    // Was a no-op: with an app theme that differs from the system one the status bar text kept the
    // system colour. The status bar follows the window style, so override it only when needed
    // (Unspecified when they match keeps following the system, so a system switch still works).
    SideEffect {
        val majorVersion = UIDevice.currentDevice.systemVersion.substringBefore('.').toIntOrNull() ?: 0
        if (majorVersion < 13) return@SideEffect

        val systemDark = UIScreen.mainScreen.traitCollection.userInterfaceStyle ==
            UIUserInterfaceStyle.UIUserInterfaceStyleDark
        val style = when {
            darkTheme == systemDark -> UIUserInterfaceStyle.UIUserInterfaceStyleUnspecified
            darkTheme -> UIUserInterfaceStyle.UIUserInterfaceStyleDark
            else -> UIUserInterfaceStyle.UIUserInterfaceStyleLight
        }
        UIApplication.sharedApplication.windows.forEach { window ->
            (window as? UIWindow)?.overrideUserInterfaceStyle = style
        }
    }
}

// Was a hardcoded 2400 px on every iPhone; use the real window height.
@OptIn(ExperimentalComposeUiApi::class)
@Composable
actual fun rememberScreenHeightPx(): Float {
    val height = LocalWindowInfo.current.containerSize.height
    return if (height > 0) height.toFloat() else 2400f
}
