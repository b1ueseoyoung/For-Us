package com.b1ueseoyoung.forus

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.b1ueseoyoung.forus.core.Term
import java.time.ZoneId

/** 배너로 알릴 계절. 지웠거나 그 계절에 이야기한 것이 없으면 없다 */
val Store.news: Term?
    get() {
        val now = now()
        val t = Launch.season?.let { s -> Term.past(now, now.atZone(ZoneId.systemDefault()).minusYears(1).toInstant()).firstOrNull { it.season == s } } ?: Term.fresh(now)
        return t?.takeIf { it.id != pair.shut && count(it) > 0 }
    }
val Store.pastTerms: List<Term> get() = began?.let { Term.past(now(), it) } ?: emptyList()

@Composable
fun SeasonCard(term: Term, news: Boolean = false, open: () -> Unit) = Box(Modifier.fillMaxWidth().tap(run = open).height(150.dp).background(LocalTone.current.ours, RoundedCornerShape(24.dp)).padding(20.dp), Alignment.BottomStart) { Txt("${term.season.label} 리포트", type(24, Suite.HEAVY, color = Hue.on)) }

@Composable
fun PastView(back: () -> Unit, report: (Term) -> Unit) {
    val store = LocalStore.current
    PageFrame("지난 리포트", back) { store.pastTerms.filter { store.count(it) > 0 }.forEach { t -> Box(Modifier.padding(bottom = 12.dp)) { SeasonCard(t) { report(t) } } } }
}

@Composable
fun ReportView(term: Term, close: () -> Unit) {
    BackHandler(onBack = close)
    Box(Modifier.fillMaxSize().background(LocalTone.current.ours).wall())
}
