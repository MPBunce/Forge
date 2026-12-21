package com.mpbunce.forge

import android.Manifest
import android.os.Bundle
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Icon
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.material.icons.filled.Add
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mpbunce.forge.ui.LargeTitle
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import com.mpbunce.forge.ui.CycleDetailScreen
import com.mpbunce.forge.ui.CyclesScreen
import com.mpbunce.forge.ui.DailyWorkScreen
import com.mpbunce.forge.ui.GoalFormScreen
import com.mpbunce.forge.ui.RunPlanScreen
import com.mpbunce.forge.ui.RunningScreen
import com.mpbunce.forge.ui.ForgeTheme
import com.mpbunce.forge.ui.LiftScreen
import com.mpbunce.forge.ui.NewCycleScreen
import com.mpbunce.forge.ui.ProgressScreen
import com.mpbunce.forge.ui.SettingsScreen
import com.mpbunce.forge.ui.SummaryDialog
import com.mpbunce.forge.ui.TodayScreen
import com.mpbunce.forge.ui.WorkoutScreen

class MainActivity : ComponentActivity() {
    private val vm: AppViewModel by viewModels()
    private val stepPermission = registerForActivityResult(ActivityResultContracts.RequestPermission()) { vm.refreshSteps() }

    override fun onResume() { super.onResume(); vm.onResume() }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Draw behind the status and navigation bars, like the iOS app fills the screen.
        androidx.core.view.WindowCompat.setDecorFitsSystemWindows(window, false)
        vm.askForSteps = { stepPermission.launch(Manifest.permission.ACTIVITY_RECOGNITION) }
        setContent { ForgeTheme { Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) { Root(vm) } } }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun Root(vm: AppViewModel) {
    val top = vm.screens.lastOrNull()
    BackHandler(enabled = top != null) { vm.back() }
    val snackbar = remember { SnackbarHostState() }
    LaunchedEffect(vm.message) {
        val m = vm.message ?: return@LaunchedEffect
        snackbar.showSnackbar(m); vm.message = null
    }
    Box(Modifier.fillMaxSize()) {
        Scaffold(
            containerColor = MaterialTheme.colorScheme.background,
            bottomBar = {
                NavigationBar(containerColor = MaterialTheme.colorScheme.surface, tonalElevation = 0.dp) {
                    Tab.values().forEach { t ->
                        NavigationBarItem(
                            selected = vm.tab == t, onClick = { vm.tab = t },
                            icon = { Icon(t.icon, t.title) }, label = { Text(t.title, fontSize = 11.sp) },
                            colors = NavigationBarItemDefaults.colors(
                                selectedIconColor = MaterialTheme.colorScheme.primary, selectedTextColor = MaterialTheme.colorScheme.primary,
                                unselectedIconColor = MaterialTheme.colorScheme.onSurfaceVariant, unselectedTextColor = MaterialTheme.colorScheme.onSurfaceVariant,
                                indicatorColor = MaterialTheme.colorScheme.surface,
                            ),
                        )
                    }
                }
            },
        ) { pad ->
            Column(Modifier.padding(pad)) {
                val cycles by vm.cycles.collectAsState()
                val plans by vm.runPlans.collectAsState()
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) { LargeTitle(vm.tab.title) }
                    // Like the iOS toolbar: an add button once there's something in the list (empty lists have their own).
                    val strength = vm.trainingKind == "Strength"
                    if (vm.tab == Tab.Cycles && (if (strength) cycles.isNotEmpty() else plans.isNotEmpty())) {
                        IconButton(onClick = { if (strength) vm.open(Screen.NewCycle) else vm.pickPlan = !vm.pickPlan }) {
                            Icon(androidx.compose.material.icons.Icons.Filled.Add, if (strength) "Add cycle" else "Add running plan", tint = MaterialTheme.colorScheme.primary)
                        }
                    }
                }
                Box(Modifier.weight(1f)) {
                    when (vm.tab) {
                        Tab.Today -> TodayScreen(vm)
                        Tab.Cycles -> CyclesScreen(vm)
                        Tab.Progress -> ProgressScreen(vm)
                        Tab.Settings -> SettingsScreen(vm, asTab = true)
                    }
                }
            }
        }
        if (top != null) Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
            when (top) {
                is Screen.Workout -> WorkoutScreen(vm, top)
                is Screen.CycleDetail -> CycleDetailScreen(vm, top.cycleId)
                is Screen.Lift -> LiftScreen(vm, top.name)
                Screen.NewCycle -> NewCycleScreen(vm)
                Screen.DailyWork -> DailyWorkScreen(vm)
                Screen.EditGoal -> GoalFormScreen(vm)
                Screen.Running -> RunningScreen(vm)
                is Screen.RunPlanDetail -> RunPlanScreen(vm, top.planId)
                Screen.Settings -> SettingsScreen(vm)
            }
        }
        SnackbarHost(snackbar, Modifier.align(Alignment.BottomCenter))
        SummaryDialog(vm)
        androidx.compose.animation.AnimatedVisibility(vm.showSplash, enter = androidx.compose.animation.EnterTransition.None, exit = androidx.compose.animation.fadeOut(androidx.compose.animation.core.tween(600))) {
            com.mpbunce.forge.ui.SplashScreen(vm::dismissSplash)
        }
    }
}
