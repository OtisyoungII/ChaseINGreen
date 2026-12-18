package com.otisexecutionsystems.chaseingreen

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.*
import androidx.compose.ui.draw.*
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.Stroke
import android.graphics.BitmapFactory
import androidx.compose.runtime.*
import androidx.compose.ui.platform.LocalContext
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.*

private val LocalBrand = compositionLocalOf<ImageBitmap?> { null }

@Composable
internal fun BrandAssets(content: @Composable () -> Unit) {
    val context = LocalContext.current.applicationContext
    val image by produceState<ImageBitmap?>(null, context) {
        val start = elapsed()
        value = withContext(Dispatchers.Default) {
            val options = BitmapFactory.Options().apply {
                inScaled = false
                inSampleSize = if (context.resources.displayMetrics.density <= 3.4f) 2 else 1
            }
            BitmapFactory.decodeResource(context.resources, R.drawable.chase_icon, options)
                ?.also { it.prepareToDraw() }?.asImageBitmap()
        }
        metric("brand_decode", start)
    }
    CompositionLocalProvider(LocalBrand provides image, content = content)
}

@Composable
internal fun BrandMark(description: String?, modifier: Modifier) {
    val image = LocalBrand.current
    if (image == null) Spacer(modifier)
    else Image(image, description, modifier)
}

@Composable
internal fun BrandHero() {
    val gold = Color(0xFFDBA640)
    val shape = RoundedCornerShape(24.dp)
    Row(Modifier.fillMaxWidth().shadow(18.dp, shape, spotColor = gold.copy(.18f)).clip(shape)
        .background(Brush.linearGradient(listOf(Color.White.copy(.14f), Color.White.copy(.05f), gold.copy(.16f))))
        .border(1.2.dp, gold.copy(.45f), shape).padding(16.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        BrandMark("ChaseINGreen mark",
            Modifier.size(64.dp).shadow(14.dp, RoundedCornerShape(18.dp), spotColor = gold.copy(.35f)))
        Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
            Text("ChaseINGreen", style = TextStyle(fontSize = 26.sp, fontWeight = FontWeight.Black,
                letterSpacing = (-.7).sp, shadow = Shadow(Color.Black.copy(.75f), Offset(1f,2f),1f),
                brush = Brush.verticalGradient(listOf(Color.White, Color(0xFFFAD67A), gold))))
            Text("Trade smarter. Protect profits.", fontSize = 16.sp, lineHeight = 19.sp,
                color = Color.White.copy(.86f), fontWeight = FontWeight.SemiBold)
        }
    }
}

@Composable
internal fun HomeLink(label: String, icon: String, action: () -> Unit) {
    val tint = Color(0xFFDBA640)
    Row(Modifier.fillMaxWidth().clickable(onClick = action).padding(vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        HomeGlyph(icon, tint)
        Text(label, color = tint, fontWeight = FontWeight.Bold, fontSize = if (icon == "pulse") 15.sp else 17.sp)
    }
}

@Composable
internal fun HomeGlyph(kind: String, color: Color) {
    Canvas(Modifier.size(21.dp)) {
        val u = size.width / 24
        fun p(x: Int, y: Int) = Offset(x*u,y*u)
        fun line(x: Int, y: Int, a: Int, b: Int) = drawLine(color,p(x,y),p(a,b),1.9f*u, StrokeCap.Round)
        fun ring(x: Int,y: Int,r: Float) = drawCircle(color,r*u,p(x,y),style = Stroke(1.8f*u))
        when (kind) {
            "discover" -> { ring(6,16,4.5f); ring(18,16,4.5f); line(2,14,6,4); line(22,14,18,4); line(10,12,14,12); line(9,5,9,11); line(15,5,15,11) }
            "broker" -> { ring(12,12,11f); line(7,17,7,9); line(7,9,12,9); line(12,6,12,17); line(12,6,17,6); line(17,6,17,17); line(6,18,18,18); line(14,10,15,10); line(14,13,15,13) }
            "plus" -> { ring(12,12,10f); line(7,12,17,12); line(12,7,12,17) }
            "shield" -> { line(3,5,12,2); line(12,2,21,5); line(3,5,5,16); line(21,5,19,16); line(5,16,12,22); line(12,22,19,16); line(12,3,12,22) }
            "pulse" -> { line(1,13,6,13); line(6,13,10,3); line(10,3,14,21); line(14,21,18,11); line(18,11,23,11) }
            "sliders" -> for ((y,x) in listOf(5 to 15,12 to 8,19 to 17)) {
                line(2,y,x-3,y); ring(x,y,2.4f); line(x+3,y,22,y)
            }
            else -> { line(2,2,2,21); line(2,21,22,21); line(5,15,11,9); line(11,9,15,13); line(15,13,22,5); line(16,5,22,5); line(22,5,22,10) }
        }
    }
}
