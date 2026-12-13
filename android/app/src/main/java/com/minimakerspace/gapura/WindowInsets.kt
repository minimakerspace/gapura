package com.minimakerspace.gapura

import android.os.Build
import android.view.View
import android.view.WindowInsets

internal fun View.applyGapuraWindowInsets() {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
        setOnApplyWindowInsetsListener { view, insets ->
            val bounds = insets.getInsets(
                WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout(),
            )
            view.setPadding(bounds.left, bounds.top, bounds.right, bounds.bottom)
            insets
        }
        requestApplyInsets()
    }
}
