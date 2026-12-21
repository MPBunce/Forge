package com.mpbunce.forge.ui

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mpbunce.forge.R
import kotlinx.coroutines.delay

/** First launch only: a marble statue and the quote the app is named for. Tap, or wait three seconds. */
@Composable
fun SplashScreen(onDone: () -> Unit) {
    val appear = remember { androidx.compose.animation.core.Animatable(0f) }
    LaunchedEffect(Unit) {
        appear.animateTo(1f, androidx.compose.animation.core.tween(800))
        delay(2200)
        onDone()
    }
    Box(
        Modifier.fillMaxSize().background(Color.Black).clickable(interactionSource = remember { MutableInteractionSource() }, indication = null) { onDone() },
    ) {
        Column(
            Modifier.fillMaxSize().systemBarsPadding().alpha(appear.value).padding(horizontal = 32.dp),
            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.SpaceBetween,
        ) {
            Box(Modifier.padding(top = 24.dp))
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(24.dp)) {
                // Fade every edge so the photo's backdrop melts into the black screen.
                Image(
                    painterResource(R.drawable.farnese_hercules), "Marble statue of the Farnese Hercules",
                    Modifier.heightIn(max = 440.dp).fillMaxWidth().drawWithContent {
                        drawContent()
                        drawRect(Brush.verticalGradient(0f to Color.Black, 0.1f to Color.Transparent, 0.8f to Color.Transparent, 1f to Color.Black))
                        drawRect(Brush.horizontalGradient(0f to Color.Black, 0.18f to Color.Transparent, 0.82f to Color.Transparent, 1f to Color.Black))
                    },
                    contentScale = ContentScale.Fit,
                )
                Text(
                    "“Man cannot remake himself without suffering, for he is both the marble and the sculptor.”",
                    color = Color(0xFFEBEBEB), fontSize = 20.sp, lineHeight = 28.sp, fontFamily = FontFamily.Serif, fontStyle = FontStyle.Italic, textAlign = TextAlign.Center,
                )
                Text("Alexis Carrel", color = Color(0xFF999999), fontSize = 15.sp, fontFamily = FontFamily.Serif)
            }
            Text("FORGE", color = Color(0xFFBFBFBF), fontSize = 17.sp, fontFamily = FontFamily.Serif, letterSpacing = 8.sp, modifier = Modifier.padding(bottom = 24.dp))
        }
    }
}
