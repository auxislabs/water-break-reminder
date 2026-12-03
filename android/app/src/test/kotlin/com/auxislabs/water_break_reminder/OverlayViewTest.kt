package com.auxislabs.water_break_reminder

import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.GradientDrawable
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowWindowManagerImpl

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [36])
class OverlayViewTest {
    private val actions = mutableListOf<String>()

    private fun windowViews(): List<View> =
        (shadowOf(app.getSystemService(WindowManager::class.java)) as ShadowWindowManagerImpl).views

    private fun show(): OverlayView = OverlayView(
        app, "Time for a break", "Sip some water", "Snooze 10 min",
        onSnooze = { actions += "snooze" },
        onDone = { actions += "done" },
        onSkip = { actions += "skip" },
    )

    private fun skip(): TextView = card().let { it.getChildAt(it.childCount - 1) as TextView }

    private fun root(): View = windowViews().single()

    private fun card(): LinearLayout = (root() as FrameLayout).getChildAt(0) as LinearLayout

    @Test
    fun addsOneFullScreenOverlayWindow() {
        show()
        val params = root().layoutParams as WindowManager.LayoutParams
        assertEquals(WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY, params.type)
        assertEquals(WindowManager.LayoutParams.MATCH_PARENT, params.width)
        assertEquals(WindowManager.LayoutParams.MATCH_PARENT, params.height)
        assertEquals(PixelFormat.TRANSLUCENT, params.format)
        assertTrue(params.flags and WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE != 0)
        assertTrue(params.flags and WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN != 0)
    }

    @Test
    fun backgroundIsDimmedAndBlocksTouches() {
        show()
        val root = root()
        assertEquals(Color.argb(140, 0, 0, 0), (root.background as ColorDrawable).color)
        assertTrue(root.isClickable)
    }

    @Test
    fun cardShowsIconTitleAndMessage() {
        show()
        val card = card()
        assertTrue(card.getChildAt(0) is ImageView)
        val texts = card.descendants<TextView>().filter { it !is Button }.map { it.text.toString() }
        assertEquals(listOf("Time for a break", "Sip some water", "Skip"), texts)
    }

    @Test
    fun buttonsAreSnoozeThenHydrated() {
        show()
        val buttons = card().descendants<Button>()
        assertEquals(listOf("Snooze 10 min", "Hydrated"), buttons.map { it.text.toString() })
        buttons.forEach { assertFalse(it.isAllCaps) }
        assertEquals(Color.WHITE, buttons[1].currentTextColor)
        assertEquals(Color.rgb(10, 132, 255), buttons[0].currentTextColor)
    }

    @Test
    fun tappingDoneCallsOnDone() {
        show()
        card().descendants<Button>()[1].performClick()
        assertEquals(listOf("done"), actions)
    }

    @Test
    fun tappingSnoozeCallsOnSnooze() {
        show()
        card().descendants<Button>()[0].performClick()
        assertEquals(listOf("snooze"), actions)
    }

    @Test
    fun skipIsAQuietLinkBelowTheButtons() {
        show()
        val skip = skip()
        assertEquals("Skip", skip.text.toString())
        assertFalse(skip is Button)
        skip.performClick()
        assertEquals(listOf("skip"), actions)
    }

    @Test
    fun lightModeUsesAWhiteCard() {
        show()
        assertEquals(Color.WHITE, (card().background as GradientDrawable).color!!.defaultColor)
        val title = card().descendants<TextView>().first { it.text == "Time for a break" }
        assertEquals(Color.rgb(28, 28, 30), title.currentTextColor)
    }

    @Test
    @Config(qualifiers = "night")
    fun darkModeUsesADarkCard() {
        show()
        assertEquals(Color.rgb(40, 40, 44), (card().background as GradientDrawable).color!!.defaultColor)
        val title = card().descendants<TextView>().first { it.text == "Time for a break" }
        val message = card().descendants<TextView>().first { it.text == "Sip some water" }
        assertEquals(Color.WHITE, title.currentTextColor)
        assertEquals(Color.rgb(174, 174, 178), message.currentTextColor)
    }

    @Test
    fun removeTakesTheOverlayAway() {
        show().remove()
        assertTrue(windowViews().isEmpty())
    }

    @Test
    fun removingTwiceIsSafe() {
        val overlay = show()
        overlay.remove()
        overlay.remove()
        assertTrue(windowViews().isEmpty())
    }
}
