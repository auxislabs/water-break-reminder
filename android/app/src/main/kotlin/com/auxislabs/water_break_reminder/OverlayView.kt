package com.auxislabs.water_break_reminder

import android.content.Context
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

/** Dimmed full-screen card drawn over other apps. Needs "Display over other apps". */
class OverlayView(
    context: Context,
    title: String,
    message: String,
    snoozeLabel: String,
    onSnooze: () -> Unit,
    onDone: () -> Unit,
    onSkip: () -> Unit,
) {
    private val windowManager = context.getSystemService(WindowManager::class.java)
    private val root: View

    init {
        val night = (context.resources.configuration.uiMode and
            Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
        val cardColor = if (night) Color.rgb(40, 40, 44) else Color.WHITE
        val textColor = if (night) Color.WHITE else Color.rgb(28, 28, 30)
        val secondaryColor = if (night) Color.rgb(174, 174, 178) else Color.rgb(99, 99, 102)
        val accent = Color.rgb(10, 132, 255)
        fun dp(v: Int) = TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP, v.toFloat(), context.resources.displayMetrics,
        ).toInt()

        val icon = ImageView(context).apply {
            setImageResource(R.drawable.ic_water_drop)
            setColorFilter(accent)
            layoutParams = LinearLayout.LayoutParams(dp(52), dp(52))
        }
        val titleView = TextView(context).apply {
            text = title
            setTextColor(textColor)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 24f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, dp(12), 0, dp(6))
        }
        val messageView = TextView(context).apply {
            text = message
            setTextColor(secondaryColor)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, dp(20))
        }

        fun button(label: String, filled: Boolean, onClick: () -> Unit) = Button(context).apply {
            text = label
            isAllCaps = false
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            setTextColor(if (filled) Color.WHITE else accent)
            background = GradientDrawable().apply {
                cornerRadius = dp(24).toFloat()
                if (filled) setColor(accent) else {
                    setColor(Color.TRANSPARENT)
                    setStroke(dp(2), accent)
                }
            }
            setOnClickListener { onClick() }
            layoutParams = LinearLayout.LayoutParams(0, dp(48), 1f).apply {
                marginStart = dp(6)
                marginEnd = dp(6)
            }
        }

        val buttons = LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            addView(button(snoozeLabel, filled = false, onSnooze))
            addView(button("Hydrated", filled = true, onDone))
        }
        val skip = TextView(context).apply {
            text = "Skip"
            setTextColor(secondaryColor)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            gravity = Gravity.CENTER
            setPadding(dp(16), dp(14), dp(16), dp(2))
            setOnClickListener { onSkip() }
        }

        val card = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(24), dp(28), dp(24), dp(24))
            background = GradientDrawable().apply {
                cornerRadius = dp(24).toFloat()
                setColor(cardColor)
            }
            addView(icon)
            addView(titleView)
            addView(messageView)
            addView(buttons, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT,
            ))
            addView(skip)
        }

        root = FrameLayout(context).apply {
            setBackgroundColor(Color.argb(140, 0, 0, 0))
            // Swallow touches outside the card so the overlay blocks the app below.
            isClickable = true
            addView(card, FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.CENTER,
            ).apply {
                marginStart = dp(28)
                marginEnd = dp(28)
            })
        }

        windowManager.addView(
            root,
            WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
                PixelFormat.TRANSLUCENT,
            ),
        )
    }

    fun remove() {
        runCatching { windowManager.removeView(root) }
    }
}
