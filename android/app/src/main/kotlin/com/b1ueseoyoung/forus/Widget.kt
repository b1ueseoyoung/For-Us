package com.b1ueseoyoung.forus

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.appwidget.AppWidgetProviderInfo
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.DashPathEffect
import android.graphics.Path
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.text.TextUtils
import android.widget.RemoteViews
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.core.content.edit
import androidx.core.graphics.createBitmap
import androidx.core.graphics.withTranslation
import com.b1ueseoyoung.forus.core.Glance
import com.b1ueseoyoung.forus.core.Remember
import com.b1ueseoyoung.forus.core.Tint
import com.b1ueseoyoung.forus.core.Wire
import com.b1ueseoyoung.forus.core.day
import com.b1ueseoyoung.forus.core.start
import java.time.Instant
import java.time.LocalDate
import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** 홈 화면의 위젯. 위젯에는 앱의 글꼴을 쓸 수 없어서 그림으로 그려 붙인다 */
class Widget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = draw(context)
    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) = draw(context)
    override fun onReceive(context: Context, intent: Intent) { super.onReceive(context, intent); if (intent.action == TURN) draw(context) }

    companion object {
        private const val TURN = "com.b1ueseoyoung.forus.TURN"
        private fun file(context: Context) = context.getSharedPreferences("glance", Context.MODE_PRIVATE)
        private fun load(context: Context): Glance? = file(context).getString("now", null)?.let { runCatching { Wire.decodeFromString(Glance.serializer(), it) }.getOrNull() }

        /** 앱이 새로 적은 요약으로 바꿔 그린다 */
        fun keep(context: Context, g: Glance?) {
            file(context).edit { if (g == null) remove("now") else putString("now", Wire.encodeToString(Glance.serializer(), g)) }
            draw(context)
            sample(context)
        }

        private fun draw(context: Context) {
            val manager = context.getSystemService(AppWidgetManager::class.java) ?: return
            val ids = manager.getAppWidgetIds(ComponentName(context, Widget::class.java))
            if (ids.isEmpty()) return
            val g = load(context)
            val now = Instant.now()
            for (id in ids) {
                val o = manager.getAppWidgetOptions(id) // 세로로 든 화면에서는 너비가 가장 좁고 높이가 가장 높다
                manager.updateAppWidget(id, view(context, g, now, o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH), o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)))
            }
            // 앱이 켜지지 않아도 자정이 지나거나 약속이 끝나면 다시 그린다. 휴대폰을 깨우지는 않는다
            val next = g?.moments(now)?.getOrNull(1) ?: return
            context.getSystemService(AlarmManager::class.java).set(AlarmManager.RTC, next.toEpochMilli(), PendingIntent.getBroadcast(context, 0, Intent(TURN, null, context, Widget::class.java), PendingIntent.FLAG_IMMUTABLE))
        }

        fun view(context: Context, g: Glance?, now: Instant, wide: Int, high: Int): RemoteViews {
            val w = if (wide > 0) wide else 160
            val h = if (high > 0) high else 160
            fun picture(night: Boolean) = WidgetArt(context, night).draw(g, now, w, h)
            return RemoteViews(context.packageName, R.layout.widget).apply {
                if (Build.VERSION.SDK_INT >= 31) setIcon(R.id.picture, "setImageIcon", Icon.createWithBitmap(picture(false)), Icon.createWithBitmap(picture(true)))
                else setImageViewBitmap(R.id.picture, picture(context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES))
                setContentDescription(R.id.picture, say(g, now))
                setOnClickPendingIntent(android.R.id.background, PendingIntent.getActivity(context, 1, Intent(Intent.ACTION_VIEW, Uri.parse("forus://chat"), context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE))
            }
        }
        private fun say(g: Glance?, now: Instant): String = if (g == null) "ForUS, 앱에서 연결하면 보여요" else listOfNotNull("${g.days(now)}일째", g.last?.let { "${g.partner}, ${it.text}" }, g.next(now)?.let { plan(it) }).joinToString(". ")
        fun plan(p: Glance.Coming): String {
            val left = Say.left(p.time.at)
            val day = when { left == 0 -> "오늘"; left == 1 -> "내일"; left < 7 -> Say.weekday(p.time.at.day()); else -> Say.short(p.time.at) }
            return listOfNotNull(day, if (p.time.hasTime) Say.clock(p.time.at) else null, p.name).joinToString(" ")
        }

        /** 위젯을 고르는 화면에 보일 예시. 안드로이드 15 부터 앱이 직접 그려 줄 수 있다 */
        private fun sample(context: Context) {
            if (Build.VERSION.SDK_INT < 35 || file(context).getInt("sample", 0) == BuildConfig.VERSION_CODE) return
            val g = Glance("민호", Tint.APRICOT, Tint.LILAC, LocalDate.now().minusDays(284).start(), Glance.Said("집 도착했어. 잘 자", Instant.now()))
            val ok = context.getSystemService(AppWidgetManager::class.java)?.setWidgetPreview(ComponentName(context, Widget::class.java), AppWidgetProviderInfo.WIDGET_CATEGORY_HOME_SCREEN, view(context, g, Instant.now(), 160, 160))
            if (ok == true) file(context).edit { putInt("sample", BuildConfig.VERSION_CODE) }
        }
    }
}

/** 아이폰의 위젯과 같은 그림. 옆으로 늘리면 마지막 말이 말풍선으로 보인다 */
class WidgetArt(private val context: Context, private val night: Boolean) {
    private val d = context.resources.displayMetrics.density
    private val big = min(context.resources.configuration.fontScale, 1.2f)
    private val look = Palette(night)
    private val area = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG)

    fun draw(g: Glance?, now: Instant, wide: Int, high: Int): Bitmap {
        val b = createBitmap((wide * d).roundToInt(), (high * d).roundToInt())
        val c = Canvas(b)
        val pad = (if (min(wide, high) < 130) 12 else 16) * d
        val w = b.width - pad * 2
        val h = b.height - pad * 2
        c.withTranslation(pad, pad) { when { g == null -> empty(this, w); wide >= 250 -> medium(this, g, now, w, h); else -> small(this, g, now, w, h) } }
        return b
    }
    private fun small(c: Canvas, g: Glance, now: Instant, w: Float, h: Float) {
        val plan = g.next(now)
        val last = g.last
        left(c, g, now, w, h, if (last != null) last.text else if (plan != null) Widget.plan(plan) else Remember.josa(g.partner, "과", "와") + " 함께", 2)
    }
    /** 겹친 두 원과 며칠째인지, 그 아래 한마디 */
    private fun left(c: Canvas, g: Glance, now: Instant, w: Float, h: Float, line: String, lines: Int) {
        val tone = Tone(g.me, g.you, night)
        val below = words(line, 13.5f, Suite.SEMIBOLD, look.sub, w, lines)
        val days = words("${g.days(now)}일째", 27f, Suite.HEAVY, look.ink, w, 1, em = -0.055f)
        val y = h - below.height - 3 * d - days.height
        rings(c, min(62 * d, (y - 4 * d) * 1.6f), tone)
        c.withTranslation(0f, y) { days.draw(this) }
        c.withTranslation(0f, h - below.height) { below.draw(this) }
    }
    private fun medium(c: Canvas, g: Glance, now: Instant, w: Float, h: Float) {
        val tone = Tone(g.me, g.you, night)
        val side = 104 * d
        val x = side + 16 * d
        left(c, g, now, side, h, g.partner, 1)
        val room = w - x
        val said = words(g.last?.text ?: "아직 받은 말이 없어요", 14.5f, Suite.MEDIUM, tone.yourInk, room - 26 * d, if (h < 100 * d) 2 else 3, 2f, -0.02f)
        val plan = g.next(now)?.let { words(Widget.plan(it), 13.5f, Suite.SEMIBOLD, look.ink, room - 18 * d, 1) }
        val tall = said.height + 18 * d
        var y = (h - tall - (plan?.let { it.height + 8 * d } ?: 0f)) / 2
        val wide = (0 until said.lineCount).maxOf { said.getLineWidth(it) } + 26 * d
        val r = 17 * d
        val shape = Path().apply { addRoundRect(x, y, x + wide, y + tall, floatArrayOf(5 * d, 5 * d, r, r, r, r, r, r), Path.Direction.CW) }
        c.drawPath(shape, area.apply { color = tone.yours.toArgb() })
        c.withTranslation(x + 13 * d, y + 9 * d) { said.draw(this) }
        if (plan == null) return
        y += tall + 8 * d
        c.drawCircle(x + 6.5f * d, y + plan.height / 2f, 4.5f * d, area.apply { color = tone.ours.toArgb() })
        c.withTranslation(x + 18 * d, y) { plan.draw(this) }
    }
    /** 아직 이어지지 않았을 때 */
    private fun empty(c: Canvas, w: Float) {
        rings(c, 62 * d, Tone(Tint.APRICOT, Tint.LILAC, night), waiting = true)
        c.withTranslation(0f, 62 * d / 1.6f + 8 * d) { words("앱에서\n연결하면 보여요", 14.5f, Suite.SEMIBOLD, look.sub, w, 2).draw(this) }
    }
    private fun rings(c: Canvas, wide: Float, tone: Tone, waiting: Boolean = false) {
        if (wide <= 0) return
        val k = wide / 160
        val l = Path().apply { addCircle(50 * k, 50 * k, 50 * k, Path.Direction.CW) }
        val r = Path().apply { addCircle(110 * k, 50 * k, 50 * k, Path.Direction.CW) }
        if (waiting) c.drawCircle(50 * k, 50 * k, 49 * k, android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply { style = android.graphics.Paint.Style.STROKE; strokeWidth = max(1.6f * k, d); color = look.sub.toArgb(); pathEffect = DashPathEffect(floatArrayOf(5 * k, 5 * k), 0f) })
        else c.drawPath(l, area.apply { color = tone.yours.toArgb() })
        c.drawPath(r, area.apply { color = tone.mine.toArgb() })
        if (!waiting) { l.op(r, Path.Op.INTERSECT); c.drawPath(l, area.apply { color = tone.ours.toArgb() }) }
    }
    private fun words(s: String, size: Float, weight: Suite, color: Color, wide: Float, lines: Int, gap: Float = 0f, em: Float = -0.02f): StaticLayout {
        val font = listOf(R.font.suite_medium, R.font.suite_semibold, R.font.suite_bold, R.font.suite_extrabold, R.font.suite_heavy)[weight.ordinal]
        val p = TextPaint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply { typeface = context.resources.getFont(font); textSize = size * d * big; letterSpacing = em; this.color = color.toArgb() }
        if (lines == 1) { val whole = p.measureText(s); if (whole > wide) p.textSize *= max(wide / whole, 0.7f) } // 자리가 모자라면 조금 줄이고, 그래도 넘치면 끝을 줄인다
        return StaticLayout.Builder.obtain(s, 0, s.length, p, ceil(wide).toInt().coerceAtLeast(1)).setMaxLines(lines).setEllipsize(TextUtils.TruncateAt.END).setIncludePad(false)
            .setLineSpacing(gap * d, 1f).setBreakStrategy(Layout.BREAK_STRATEGY_SIMPLE).build()
    }
}
