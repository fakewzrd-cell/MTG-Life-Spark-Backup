package app.lifespark.mtg.wear

import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.os.Build
import android.text.TextUtils
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.TypedValue
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.window.OnBackInvokedDispatcher
import androidx.fragment.app.FragmentActivity
import androidx.wear.ambient.AmbientModeSupport
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.random.Random

class OrbitActivity : FragmentActivity(), AmbientModeSupport.AmbientCallbackProvider {
    private val store by lazy { getSharedPreferences("standalone", MODE_PRIVATE) }
    private val clock = Handler(Looper.getMainLooper())
    private lateinit var match: Match
    private lateinit var face: OrbitFace
    private var screen = Screen.LIFE
    private var wakeScreen = Screen.LIFE
    private var ambient = false
    private var setupPlayers = 4
    private var setupLife = Match.DEFAULT_LIFE
    private var setupTurns = false
    private var setupConfirmOpen = false
    private var resetConfirmOpen = false
    private var setupScrollY = 0
    private var setupScroll: ScrollView? = null
    private var sourceSeat = 1
    private var sourcePartner = 0
    private var selectedCounter = -1
    private var counterPickerOpen = false
    private var counterPickerScrollY = 0
    private var counterPickerScroll: ScrollView? = null
    private var attackAmount = 3
    private var attackKind = Match.ATTACK_DAMAGE
    private var attackPartner = 0
    private var attackTargets = booleanArrayOf()
    private var attackFocus = 1
    private var lastRotaryAt = 0L
    private val companion by lazy { CompanionClient(this) }
    private var companionMode = false
    private var companionPending = false
    private var companionViewId: String? = null
    private var companionCounter = "treasure"
    private var companionSource: String? = null
    private var companionPartner = false
    private var palette = WearTheme.of(WearPrefs.THEME_SLATE)
    private var settingsReturn = Screen.POD
    private var chanceMode = 20
    private var chanceResult: String? = null
    private var settingsScrollY = 0
    private var settingsScroll: ScrollView? = null
    private var podScrollY = 0
    private var podScroll: ScrollView? = null
    private var podTouching = false
    private var podSnap: Runnable? = null
    private var animateWheel = false
    private var wheelSlot = 0
    private var commanderArt: Bitmap? = null
    private var commanderArtUrl: String? = null
    private var commanderArtLoading: String? = null
    private val io = Executors.newSingleThreadExecutor()
    private val sensors by lazy { getSystemService(SENSOR_SERVICE) as SensorManager }
    private val bloodMotion = BloodMotion()
    private var bloodSensorOn = false
    private val bloodListener = object : SensorEventListener {
        override fun onSensorChanged(event: SensorEvent) {
            bloodMotion.onGravity(event.values[0], event.values[1])
            if (::face.isInitialized) face.invalidate()
        }

        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
    }
    private val staleTick = object : Runnable {
        override fun run() {
            if (companionMode) {
                render()
                clock.postDelayed(this, 2000)
            }
        }
    }
    private val tick = object : Runnable {
        override fun run() {
            if (screen == Screen.TURN && match.trackTurns) {
                render()
                clock.postDelayed(this, 1000)
            }
        }
    }

    override fun attachBaseContext(newBase: Context) {
        super.attachBaseContext(WearPrefs.wrap(newBase))
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        palette = WearTheme.of(WearPrefs.theme(this))
        val v4 = store.getString("match_v4", null)
        val v3 = store.getString("match_v3", null)
        val v2 = store.getString("match_v2", null)
        val legacy = store.getString("life_v1", null)
        match = Match.restore(v4, v3, v2, legacy)
        screen = if (v4 == null && v3 == null && v2 == null && legacy == null) Screen.SETUP else Screen.LIFE
        if (store.getBoolean("resume_settings", false)) {
            store.edit().remove("resume_settings").apply()
            settingsReturn = Screen.WHEEL
            screen = Screen.SETTINGS
        }
        companionMode = store.getBoolean("companion_mode", false)
        companionViewId = store.getString("companion_view", null)
        if (companionMode) {
            restoreCompanionTable()
            clearMissingCompanionView()
            if (screen != Screen.SETTINGS) screen = Screen.LIFE
        }
        face = OrbitFace()
        setContentView(face)
        AmbientModeSupport.attach(this)
        companion.refresh()
        if (Build.VERSION.SDK_INT >= 33) {
            onBackInvokedDispatcher.registerOnBackInvokedCallback(
                OnBackInvokedDispatcher.PRIORITY_DEFAULT,
            ) {
                if (!consumeBack()) finish()
            }
        }
        render()
    }

    override fun getAmbientCallback(): AmbientModeSupport.AmbientCallback =
        object : AmbientModeSupport.AmbientCallback() {
            override fun onEnterAmbient(ambientDetails: Bundle?) {
                ambient = true
                wakeScreen = if (screen == Screen.AMBIENT) Screen.LIFE else screen
                screen = Screen.AMBIENT
                if (companionMode) companion.refresh()
                syncBloodMotion()
                render()
            }

            override fun onExitAmbient() {
                ambient = false
                screen = wakeScreen
                if (companionMode) companion.refresh()
                render()
            }

            override fun onUpdateAmbient() {
                if (!ambient) return
                if (companionMode) companion.refresh()
                render()
            }
        }

    override fun onResume() {
        super.onResume()
        face.isFocusable = true
        face.isFocusableInTouchMode = true
        face.requestFocus()
        companion.refresh()
        syncBloodMotion()
    }

    override fun onStart() {
        super.onStart()
        CompanionStore.listener = {
            runOnUiThread {
                persistCompanionTable()
                clearMissingCompanionView()
                render()
            }
        }
        companion.refresh()
    }

    override fun onStop() {
        CompanionStore.listener = null
        super.onStop()
    }

    override fun onPause() {
        stopBloodMotion()
        super.onPause()
    }

    override fun onDestroy() {
        clock.removeCallbacks(tick)
        clock.removeCallbacks(staleTick)
        CompanionStore.listener = null
        io.shutdownNow()
        super.onDestroy()
    }

    override fun onKeyUp(keyCode: Int, event: KeyEvent): Boolean {
        if (keyCode == KeyEvent.KEYCODE_BACK && consumeBack()) return true
        return super.onKeyUp(keyCode, event)
    }

    override fun onGenericMotionEvent(event: MotionEvent): Boolean {
        if (event.action == MotionEvent.ACTION_SCROLL &&
            event.isFromSource(InputDevice.SOURCE_ROTARY_ENCODER)
        ) {
            val now = System.currentTimeMillis()
            if (now - lastRotaryAt < 55) return true
            lastRotaryAt = now
            val delta = if (event.getAxisValue(MotionEvent.AXIS_SCROLL) > 0f) 1 else -1
            rotary(delta)
            return true
        }
        return super.onGenericMotionEvent(event)
    }

    private fun rotary(delta: Int) {
        haptic()
        when (screen) {
            Screen.LIFE -> if (companionMode) companionAdjust("life", delta) else change { match.adjust(delta) }
            Screen.POISON -> if (companionMode) companionAdjust("poison", delta) else change { match.adjustPoison(delta) }
            Screen.COMMANDER -> if (companionMode) {
                companionAdjust("cmd", delta, fromPlayerId = companionSource, partner = companionPartner)
            } else {
                change { match.adjustCommander(sourceSeat, sourcePartner, delta) }
            }
            Screen.COUNTER -> if (counterPickerOpen) {
                counterPickerScroll?.smoothScrollBy(0, delta * dp(36))
            } else if (companionMode) {
                if (companionCounter == "poison") companionAdjust("poison", delta)
                else companionAdjust("counter", delta, counter = companionCounter)
            } else if (selectedCounter < 0) {
                change { match.adjustPoison(delta) }
            } else {
                change { match.adjustCounter(selectedCounter, delta) }
            }
            Screen.ATTACK -> {
                attackAmount = (attackAmount + delta).coerceIn(0, 999)
                render()
            }
            Screen.SETUP -> setupScroll?.smoothScrollBy(0, delta * dp(36))
            Screen.SETTINGS -> settingsScroll?.smoothScrollBy(0, delta * dp(36))
            Screen.POD -> podScroll?.smoothScrollBy(0, delta * dp(36))
            Screen.CHANCE -> {
                cycleChance(delta)
                render()
            }
            else -> Unit
        }
    }

    private fun consumeBack(): Boolean {
        return when (screen) {
            Screen.LIFE, Screen.AMBIENT -> if (resetConfirmOpen) {
                resetConfirmOpen = false
                render()
                true
            } else {
                false
            }
            Screen.SETUP -> if (setupConfirmOpen) {
                setupConfirmOpen = false
                render()
                true
            } else if (companionMode || hasSave()) {
                show(Screen.LIFE)
                true
            } else {
                false
            }
            Screen.COUNTER -> if (counterPickerOpen) {
                closeCounterPicker()
                render()
                true
            } else {
                show(Screen.LIFE)
                true
            }
            Screen.SETTINGS -> {
                show(settingsReturn)
                true
            }
            else -> {
                show(Screen.LIFE)
                true
            }
        }
    }

    private fun hasSave() =
        store.contains("match_v4") || store.contains("match_v3") ||
            store.contains("match_v2") || store.contains("life_v1")

    private fun show(next: Screen) {
        animateWheel = next == Screen.WHEEL && screen != Screen.WHEEL
        if (next != screen) haptic(if (next == Screen.WHEEL) HapticFeedbackConstants.CONFIRM else HapticFeedbackConstants.CONTEXT_CLICK)
        screen = next
        if (next != Screen.COUNTER) closeCounterPicker()
        if (next != Screen.SETUP) {
            setupConfirmOpen = false
            setupScrollY = 0
            setupScroll = null
        }
        if (next != Screen.SETTINGS) {
            settingsScrollY = 0
            settingsScroll = null
        }
        if (next != Screen.POD) {
            clearPodSnap()
            podScrollY = 0
            podScroll = null
            podTouching = false
        }
        if (next != Screen.LIFE) resetConfirmOpen = false
        if (next == Screen.COMMANDER) ensureSource()
        if (next == Screen.ATTACK) prepareAttack()
        clock.removeCallbacks(tick)
        clock.removeCallbacks(staleTick)
        if (next == Screen.TURN) clock.post(tick)
        if (companionMode) clock.post(staleTick)
        render()
    }

    private fun persist() {
        store.edit()
            .putString("match_v4", match.save())
            .remove("match_v3")
            .remove("match_v2")
            .remove("life_v1")
            .apply()
    }

    private fun change(action: () -> Unit) {
        val before = match.save()
        action()
        if (before == match.save()) return
        persist()
        render()
    }

    private fun render() {
        clearPodSnap()
        face.removeAllViews()
        val customBg = screen != Screen.AMBIENT &&
            WearPrefs.background(this) != WearPrefs.BACKGROUND_PLAIN
        face.setBackgroundColor(
            when {
                screen == Screen.AMBIENT -> AMBIENT_BG
                customBg -> 0x00000000
                else -> BG
            },
        )
        if (WearPrefs.background(this) == WearPrefs.BACKGROUND_COMMANDER) ensureCommanderArt()
        syncBloodMotion()
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        when (screen) {
            Screen.SETUP -> {
                drawSetup()
                if (setupConfirmOpen) drawSetupConfirm()
            }
            Screen.LIFE -> {
                if (companionMode) drawCompanionLife() else drawLife()
                if (resetConfirmOpen) {
                    drawConfirm(
                        getString(R.string.reset, match.startingLife),
                        getString(R.string.confirm_reset),
                        {
                            resetConfirmOpen = false
                            change(match::resetSeat)
                            show(Screen.LIFE)
                        },
                    ) {
                        resetConfirmOpen = false
                        render()
                    }
                }
            }
            Screen.POD -> if (companionMode) drawCompanionPod() else drawPod()
            Screen.WHEEL -> if (companionMode) drawCompanionWheel() else drawWheel()
            Screen.POISON -> if (companionMode) drawCompanionMetric(
                getString(R.string.poison),
                companionSeat()?.poison ?: 0,
                getString(R.string.poison_of),
                (companionSeat()?.poison ?: 0) >= Match.POISON_KO,
            ) { delta -> companionAdjust("poison", delta) } else drawMetric(
                getString(R.string.poison),
                match.poison,
                getString(R.string.poison_of),
                match.poison >= Match.POISON_KO,
            ) { delta -> match.adjustPoison(delta) }
            Screen.COMMANDER -> if (companionMode) drawCompanionCommander() else drawCommander()
            Screen.COUNTER -> {
                if (companionMode) drawCompanionCounter() else drawCounter()
                if (counterPickerOpen) drawCounterOverlay()
            }
            Screen.ATTACK -> drawAttack()
            Screen.TURN -> if (companionMode) drawCompanionTurn() else drawTurn()
            Screen.AMBIENT -> drawAmbient()
            Screen.SETTINGS -> drawSettings()
            Screen.CHANCE -> drawChance()
        }
        face.invalidate()
        animateWheel = false
    }

    private fun drawLife() {
        val name = buttonLabel(seatName(match.selected), 12f, MINT).apply {
            contentDescription = getString(R.string.open_pod)
            setOnClickListener { show(Screen.POD) }
        }
        face.addView(name, position(60, 28, Gravity.TOP or Gravity.START, 36))
        face.addView(joinTableButton(), position(58, 28, Gravity.TOP or Gravity.END, 36))
        if (match.life <= 0) {
            placeCenter(skullMark { confirmReset() }, width = 84, height = 84)
        } else {
            val total = TextView(this).apply {
                gravity = Gravity.CENTER
                typeface = Typeface.create("sans-serif-condensed", Typeface.BOLD)
                includeFontPadding = false
                maxLines = 1
                setAutoSizeTextTypeUniformWithConfiguration(16, 56, 1, TypedValue.COMPLEX_UNIT_SP)
                accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE
                text = getString(R.string.life_number, match.life)
                contentDescription = getString(R.string.life_total, match.life)
                setTextColor(if (match.lethal) CORAL else IVORY)
                setOnClickListener { show(Screen.WHEEL) }
                setOnLongClickListener {
                    confirmReset()
                    true
                }
            }
            placeCenter(total)
        }
        addStep(-1, Gravity.START) { match.adjust(-1) }
        addStep(1, Gravity.END) { match.adjust(1) }
        if (match.life <= 0) {
            val reset = button(R.string.confirm_reset, 12f, MINT).apply {
                setOnClickListener { confirmReset() }
            }
            face.addView(reset, position(76, 30, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL, 36))
        } else {
            val actions = button(R.string.actions, 11f, GOLD).apply {
                setOnClickListener { show(Screen.WHEEL) }
            }
            val commander = buttonLabel(
                getString(R.string.commander_count, match.maxCommander()),
                11f,
                if (match.maxCommander() >= Match.COMMANDER_KO) CORAL else GOLD,
            ).apply { setOnClickListener { show(Screen.COMMANDER) } }
            face.addView(chipRow(actions, commander), bottomRowParams(36))
        }
    }

    private fun drawWheel() {
        wheelSlot = 0
        addWheel(R.drawable.ic_action_attack, R.string.attack, Gravity.TOP or Gravity.START, 32) { show(Screen.ATTACK) }
        addWheel(R.drawable.ic_action_chance, R.string.chance, Gravity.TOP or Gravity.END, 32) { show(Screen.CHANCE) }
        addWheel(R.drawable.ic_action_commander, R.string.commander, Gravity.START or Gravity.CENTER_VERTICAL, 16) { show(Screen.COMMANDER) }
        addWheel(R.drawable.ic_action_counters, R.string.counters, Gravity.END or Gravity.CENTER_VERTICAL, 16) { show(Screen.COUNTER) }
        if (match.trackTurns) {
            addWheel(R.drawable.ic_action_turn, R.string.turn, Gravity.BOTTOM or Gravity.START, 32) { show(Screen.TURN) }
        } else {
            addWheel(R.drawable.ic_action_pod, R.string.pod, Gravity.BOTTOM or Gravity.START, 32) { show(Screen.POD) }
        }
        addWheel(R.drawable.ic_action_settings, R.string.settings, Gravity.BOTTOM or Gravity.END, 32) { openSettings(Screen.WHEEL) }
        if (match.life <= 0) {
            val center = skullMark { show(Screen.LIFE) }
            center.contentDescription = getString(R.string.back)
            face.addView(center, FrameLayout.LayoutParams(dp(56), dp(56), Gravity.CENTER))
        } else {
            val center = buttonLabel(getString(R.string.life_number, match.life), 20f, IVORY).apply {
                contentDescription = getString(R.string.back)
                setOnClickListener { show(Screen.LIFE) }
            }
            face.addView(center, FrameLayout.LayoutParams(dp(56), dp(56), Gravity.CENTER))
        }
    }

    private fun drawMetric(
        label: String,
        value: Int,
        subtitle: String,
        lethal: Boolean,
        adjust: (Int) -> Unit,
    ) {
        val title = buttonLabel(label, 12f, MINT).apply { setOnClickListener { show(Screen.LIFE) } }
        face.addView(title, position(88, 28, Gravity.TOP or Gravity.CENTER_HORIZONTAL, 28))
        val total = metricValue(value, lethal)
        placeCenter(total)
        face.addView(textLabel(subtitle, 11f, GOLD), position(120, 20, Gravity.CENTER_HORIZONTAL or Gravity.BOTTOM, 56))
        addStep(-1, Gravity.START, adjust)
        addStep(1, Gravity.END, adjust)
        addDone()
    }

    private fun drawCommander() {
        if (match.playerCount < 2) {
            emptyState(R.string.commander, R.string.no_source)
            return
        }
        ensureSource()
        val source = buttonLabel(seatName(sourceSeat), 12f, GOLD).apply {
            setOnClickListener {
                sourceSeat = nextOpponent(sourceSeat)
                render()
            }
        }
        val a = button(R.string.partner_a, 12f, if (sourcePartner == 0) MINT else IVORY).apply {
            setOnClickListener { sourcePartner = 0; render() }
        }
        val b = button(R.string.partner_b, 12f, if (sourcePartner == 1) MINT else IVORY).apply {
            setOnClickListener { sourcePartner = 1; render() }
        }
        face.addView(chipRow(source, a, b), topRowParams(24))
        val value = match.commander(sourceSeat, sourcePartner)
        placeCenter(metricValue(value, value >= Match.COMMANDER_KO), height = 72)
        face.addView(textLabel(getString(R.string.commander_of), 11f, GOLD), position(80, 18, Gravity.CENTER_HORIZONTAL or Gravity.BOTTOM, 58))
        addStep(-1, Gravity.START) { match.adjustCommander(sourceSeat, sourcePartner, -1) }
        addStep(1, Gravity.END) { match.adjustCommander(sourceSeat, sourcePartner, 1) }
        addDone()
    }

    private fun drawCounter() {
        val poisonPage = selectedCounter < 0
        val title = buttonLabel(
            if (poisonPage) getString(R.string.poison) else getString(counterName(selectedCounter)),
            12f,
            MINT,
        ).apply {
            setOnClickListener {
                selectedCounter = if (poisonPage) Match.COUNTER_TAX else selectedCounter + 1
                if (selectedCounter >= Match.COUNTER_COUNT) selectedCounter = -1
                render()
            }
            setOnLongClickListener {
                counterPickerOpen = true
                render()
                true
            }
        }
        face.addView(title, position(96, 28, Gravity.TOP or Gravity.CENTER_HORIZONTAL, 28))
        if (poisonPage) {
            placeCenter(metricValue(match.poison, match.poison >= Match.POISON_KO))
            face.addView(
                textLabel(getString(R.string.poison_of), 11f, GOLD),
                position(120, 20, Gravity.CENTER_HORIZONTAL or Gravity.BOTTOM, 56),
            )
            addStep(-1, Gravity.START) { match.adjustPoison(-1) }
            addStep(1, Gravity.END) { match.adjustPoison(1) }
        } else {
            placeCenter(metricValue(match.counter(selectedCounter), false))
            addStep(-1, Gravity.START) { match.adjustCounter(selectedCounter, -1) }
            addStep(1, Gravity.END) { match.adjustCounter(selectedCounter, 1) }
        }
        addDone()
    }

    private fun counterName(index: Int) = when (index) {
        Match.COUNTER_TREASURE -> R.string.treasure
        Match.COUNTER_ENERGY -> R.string.energy
        Match.COUNTER_EXPERIENCE -> R.string.experience
        Match.COUNTER_RADIATION -> R.string.radiation
        else -> R.string.tax
    }

    private fun drawAttack() {
        if (match.playerCount < 2) {
            emptyState(R.string.attack, R.string.need_targets)
            return
        }
        if (attackFocus !in attackTargets.indices || attackFocus == match.selected) {
            attackFocus = nextOpponent(match.selected)
        }
        val mark = if (attackTargets.getOrElse(attackFocus) { false }) R.string.target_on else R.string.target_off
        val target = buttonLabel(
            getString(R.string.attack_target, getString(mark), seatName(attackFocus)),
            12f,
            GOLD,
        ).apply {
            setOnClickListener {
                attackFocus = nextOpponent(attackFocus)
                render()
            }
            setOnLongClickListener {
                if (attackFocus in attackTargets.indices) {
                    attackTargets[attackFocus] = !attackTargets[attackFocus]
                    if (attackTargets.none { it }) attackTargets[attackFocus] = true
                }
                render()
                true
            }
        }
        face.addView(target, position(108, 28, Gravity.TOP or Gravity.CENTER_HORIZONTAL, 22))
        placeCenter(metricValue(attackAmount, false), height = 72, yOffset = -10)
        addStep(-1, Gravity.START, preview = true) { attackAmount = (attackAmount - 1).coerceAtLeast(0); render() }
        addStep(1, Gravity.END, preview = true) { attackAmount = (attackAmount + 1).coerceAtMost(999); render() }
        val kindLabel = when (attackKind) {
            Match.ATTACK_COMMANDER -> R.string.kind_commander
            Match.ATTACK_INFECT -> R.string.kind_infect
            else -> R.string.kind_damage
        }
        val kind = button(kindLabel, 11f, GOLD).apply {
            setOnClickListener {
                attackKind = (attackKind + 1) % 3
                render()
            }
        }
        val extras = mutableListOf<View>(kind)
        if (attackKind == Match.ATTACK_COMMANDER) {
            extras.add(
                button(
                    if (attackPartner == 0) R.string.partner_a else R.string.partner_b,
                    11f,
                    MINT,
                ).apply {
                    setOnClickListener { attackPartner = 1 - attackPartner; render() }
                },
            )
        }
        face.addView(chipRow(*extras.toTypedArray()), bottomRowParams(56))
        val apply = button(R.string.apply, 12f, MINT).apply {
            isEnabled = attackAmount > 0 && attackTargets.any { it }
            setOnClickListener {
                change {
                    match.applyAttack(
                        attackTargets.indices.filter { attackTargets[it] },
                        attackAmount,
                        attackKind,
                        attackPartner,
                    )
                }
                show(Screen.LIFE)
            }
        }
        face.addView(apply, position(72, 30, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL, 22))
    }

    private fun drawTurn() {
        if (!match.trackTurns) {
            show(Screen.LIFE)
            return
        }
        face.addView(text(R.string.turn, 12f, MINT), position(72, 22, Gravity.TOP or Gravity.CENTER_HORIZONTAL, 24))
        val body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
        }
        body.addView(textLabel(seatName(match.turn), 20f, IVORY))
        val elapsed = match.elapsed(System.currentTimeMillis()) / 1000
        body.addView(textLabel(getString(R.string.timer_value, elapsed / 60, elapsed % 60), 22f, GOLD))
        body.addView(textLabel(getString(R.string.round_n, match.round), 11f, MINT))
        face.addView(body, FrameLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT, Gravity.CENTER).apply {
            setMargins(dp(40), dp(36), dp(40), dp(56))
        })
        val timer = button(if (match.timerRunning) R.string.timer_pause else R.string.timer_start, 11f, GOLD).apply {
            setOnClickListener { change { match.toggleTimer() } }
        }
        val pass = button(R.string.pass, 11f, MINT).apply {
            setOnClickListener { change { match.passTurn() } }
        }
        face.addView(chipRow(timer, pass), bottomRowParams(28))
    }

    private fun drawAmbient() {
        val hint = textLabel(
            if (match.trackTurns && match.turn == 0) getString(R.string.your_turn) else getString(R.string.round_n, match.round),
            11f,
            MINT,
        )
        val ambientLife = if (companionMode) companionSeat()?.life else match.seatLife(0)
        val life = when {
            companionMode && ambientLife == null -> text(R.string.waiting_phone, 16f, IVORY)
            ambientLife != null && ambientLife <= 0 -> skullMark(null).apply {
                layoutParams = LinearLayout.LayoutParams(dp(56), dp(56))
            }
            else -> textLabel(getString(R.string.life_number, ambientLife ?: match.seatLife(0)), 42f, IVORY)
        }
        val wake = text(R.string.ambient_hint, 11f, GOLD)
        val body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setOnClickListener {
                ambient = false
                show(wakeScreen)
            }
        }
        if (companionMode && companionTable()?.trackTurns == true) {
            val table = companionTable()
            body.addView(
                textLabel(
                    table?.activeSeat?.name ?: getString(R.string.turn),
                    11f,
                    MINT,
                ),
            )
        } else if (!companionMode && match.trackTurns) {
            body.addView(hint)
        }
        body.addView(life)
        body.addView(wake)
        face.addView(body, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT, Gravity.CENTER).apply {
            setMargins(dp(36), dp(36), dp(36), dp(36))
        })
    }

    private fun drawPod() {
        val rows = (0 until match.playerCount).map { seat ->
            val ko = match.seatLife(seat) <= 0 ||
                match.seatPoison(seat) >= Match.POISON_KO ||
                match.seatMaxCommander(seat) >= Match.COMMANDER_KO
            val color = when {
                seat == match.selected -> MINT
                ko -> CORAL
                else -> IVORY
            }
            podPlayerRow(
                name = seatName(seat),
                life = match.seatLife(seat).toString(),
                color = color,
                dimmed = ko && seat != match.selected,
            ) {
                match.select(seat)
                persist()
                show(Screen.LIFE)
            }
        }
        val join = joinTableButton()
        val fresh = button(R.string.new_match, 12f, GOLD).apply {
            setOnClickListener {
                setupPlayers = match.playerCount
                setupLife = match.startingLife
                setupTurns = match.trackTurns
                show(Screen.SETUP)
            }
        }
        drawPodList(rows, listOf(join, fresh))
    }

    private fun drawSetup() {
        val body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(36), dp(32), dp(36), dp(36))
        }
        val table = button(R.string.table, 11f, GOLD).apply {
            setOnClickListener { enterCompanion() }
        }
        body.addView(table, LinearLayout.LayoutParams(dp(72), dp(30)).apply {
            bottomMargin = dp(8)
        })
        body.addView(stepper(R.string.players, setupPlayers.toString(), {
            setupPlayers = (setupPlayers - 1).coerceAtLeast(Match.MIN_PLAYERS)
            render()
        }, {
            setupPlayers = (setupPlayers + 1).coerceAtMost(Match.MAX_PLAYERS)
            render()
        }))
        body.addView(stepper(R.string.starting_life, setupLife.toString(), {
            setupLife = cycleLife(-1)
            render()
        }, {
            setupLife = cycleLife(1)
            render()
        }))
        body.addView(stepper(
            R.string.track_turns,
            getString(if (setupTurns) R.string.turns_on else R.string.turns_off),
            { setupTurns = !setupTurns; render() },
            { setupTurns = !setupTurns; render() },
        ))
        val start = button(R.string.start, 13f, MINT).apply {
            setOnClickListener {
                if (hasSave()) {
                    setupConfirmOpen = true
                    render()
                } else {
                    startMatch()
                }
            }
        }
        body.addView(start, LinearLayout.LayoutParams(dp(84), dp(32)).apply {
            topMargin = dp(8)
        })
        val scroll = ScrollView(this).apply {
            isFillViewport = true
            addView(body)
            setOnScrollChangeListener { _, _, y, _, _ -> setupScrollY = y }
            post { scrollTo(0, setupScrollY) }
        }
        setupScroll = scroll
        face.addView(scroll, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
    }

    private fun drawSetupConfirm() {
        drawConfirm(
            getString(R.string.replace_match),
            getString(R.string.start),
            {
                setupConfirmOpen = false
                startMatch()
            },
        ) {
            setupConfirmOpen = false
            render()
        }
    }

    private fun drawConfirm(
        message: String,
        confirmLabel: String,
        confirm: () -> Unit,
        cancel: () -> Unit,
    ) {
        val scrim = View(this).apply {
            setBackgroundColor(BG)
            setOnClickListener { cancel() }
        }
        face.addView(scrim, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        val body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(18), dp(40), dp(18), dp(36))
        }
        body.addView(
            textLabel(message, 14f, IVORY).apply { maxLines = 5 },
            LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply {
                bottomMargin = dp(10)
            },
        )
        body.addView(
            buttonLabel(confirmLabel, 14f, MINT).apply { setOnClickListener { confirm() } },
            LinearLayout.LayoutParams(MATCH_PARENT, dp(40)).apply {
                topMargin = dp(3)
                bottomMargin = dp(3)
            },
        )
        body.addView(
            buttonLabel(getString(android.R.string.cancel), 14f, GOLD).apply {
                setOnClickListener { cancel() }
            },
            LinearLayout.LayoutParams(MATCH_PARENT, dp(40)).apply {
                topMargin = dp(3)
                bottomMargin = dp(3)
            },
        )
        val scroll = ScrollView(this).apply {
            isFillViewport = true
            addView(body)
        }
        face.addView(scroll, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
    }

    private fun phoneTableReady(): Boolean {
        val table = companionTable()
        return table != null && table.sharing && table.started
    }

    private fun joinTableButton() = button(
        if (phoneTableReady()) R.string.join_table else R.string.table,
        11f,
        MINT,
    ).apply {
        contentDescription = getString(R.string.join_table_hint)
        setOnClickListener { enterCompanion() }
    }

    private fun enterCompanion() {
        companionMode = true
        persistCompanion()
        companion.refresh()
        show(Screen.LIFE)
    }

    private fun leaveCompanion() {
        companionMode = false
        companionPending = false
        companionViewId = null
        persistCompanion()
        store.edit().remove("companion_table").apply()
        clock.removeCallbacks(staleTick)
        show(if (hasSave()) Screen.LIFE else Screen.SETUP)
    }

    private fun persistCompanion() {
        store.edit()
            .putBoolean("companion_mode", companionMode)
            .putString("companion_view", companionViewId)
            .apply()
    }

    private fun persistCompanionTable() {
        val json = CompanionStore.lastJson ?: return
        store.edit().putString("companion_table", json).apply()
    }

    private fun restoreCompanionTable() {
        if (CompanionStore.table != null) return
        CompanionStore.update(store.getString("companion_table", null))
    }

    private fun companionTable() = CompanionStore.table

    private fun companionSeat(): CompanionSeat? = companionTable()?.seatForView(companionViewId)

    private fun clearMissingCompanionView() {
        val table = companionTable() ?: return
        val viewId = companionViewId ?: return
        if (table.seats.any { it.playerId == viewId }) return
        companionViewId = null
        persistCompanion()
    }

    private fun companionCanEdit(): Boolean {
        val table = companionTable() ?: return false
        val seat = companionSeat() ?: return false
        return !table.spectator &&
            table.sharing &&
            table.started &&
            !table.stale(System.currentTimeMillis()) &&
            seat.playerId.isNotBlank() &&
            !companionPending
    }

    private fun companionCanEndTurn(): Boolean {
        val table = companionTable() ?: return false
        return table.canEndTurn &&
            table.sharing &&
            table.started &&
            !table.stale(System.currentTimeMillis()) &&
            !companionPending
    }

    private fun companionAdjust(
        op: String,
        delta: Int,
        counter: String? = null,
        fromPlayerId: String? = null,
        partner: Boolean = false,
    ) {
        val table = companionTable() ?: return
        val playerId = if (op == "turn") {
            table.activePlayerId ?: companionSeat()?.playerId
        } else {
            companionSeat()?.playerId
        }
        if (playerId.isNullOrBlank()) return
        if (op == "turn") {
            if (!companionCanEndTurn()) return
        } else if (!companionCanEdit()) {
            return
        }
        companionPending = true
        render()
        companion.send(table, playerId, op, delta, counter, fromPlayerId, partner) { ok ->
            runOnUiThread {
                companionPending = false
                if (ok) companion.refresh()
                render()
            }
        }
    }

    private fun companionStatus(): String {
        val table = companionTable()
        return when {
            table == null || !table.sharing || !table.started -> getString(R.string.waiting_phone)
            table.stale(System.currentTimeMillis()) -> getString(R.string.stale)
            companionPending -> getString(R.string.pending)
            table.spectator -> getString(R.string.spectator)
            else -> getString(R.string.live)
        }
    }

    private fun drawCompanionLife() {
        val table = companionTable()
        val seat = companionSeat()
        if (table == null || !table.sharing || !table.started || seat == null) {
            face.addView(brandMark(32), position(40, 40, Gravity.TOP or Gravity.CENTER_HORIZONTAL, 36))
            face.addView(text(R.string.waiting_phone, 14f, IVORY), FrameLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT, Gravity.CENTER).apply {
                setMargins(dp(40), dp(12), dp(40), 0)
            })
            val solo = button(R.string.standalone, 12f, MINT).apply { setOnClickListener { leaveCompanion() } }
            face.addView(solo, position(72, 32, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL, 24))
            return
        }
        val name = buttonLabel(seat.name, 12f, MINT).apply { setOnClickListener { show(Screen.POD) } }
        face.addView(name, position(60, 28, Gravity.TOP or Gravity.START, 36))
        face.addView(textLabel(companionStatus(), 10f, GOLD), position(58, 24, Gravity.TOP or Gravity.END, 36))
        if (seat.life <= 0) {
            placeCenter(skullMark { show(Screen.WHEEL) }, width = 84, height = 84)
        } else {
            val total = metricValue(seat.life, seat.eliminated || seat.life <= 0).apply {
                contentDescription = getString(R.string.actions)
                setOnClickListener { show(Screen.WHEEL) }
            }
            placeCenter(total)
        }
        if (companionCanEdit()) {
            addStep(-1, Gravity.START) { companionAdjust("life", -1) }
            addStep(1, Gravity.END) { companionAdjust("life", 1) }
        }
        if (table.trackTurns) {
            val turnHint = table.activeSeat?.name ?: getString(R.string.turn)
            face.addView(
                textLabel(turnHint, 11f, GOLD),
                position(120, 20, Gravity.CENTER_HORIZONTAL or Gravity.BOTTOM, 64),
            )
        }
        val lead = if (companionCanEndTurn()) {
            button(R.string.end_turn, 11f, MINT).apply {
                setOnClickListener { companionAdjust("turn", 1) }
            }
        } else if (table.trackTurns) {
            button(R.string.turn, 11f, GOLD).apply { setOnClickListener { show(Screen.TURN) } }
        } else {
            button(R.string.actions, 11f, GOLD).apply { setOnClickListener { show(Screen.WHEEL) } }
        }
        val commander = buttonLabel(getString(R.string.commander_count, seat.commanderDamageTotal), 11f, GOLD).apply {
            setOnClickListener { show(Screen.COMMANDER) }
        }
        face.addView(chipRow(lead, commander), bottomRowParams(36))
    }

    private fun drawCompanionTurn() {
        val table = companionTable()
        if (table == null || !table.sharing || !table.started || !table.trackTurns) {
            show(Screen.LIFE)
            return
        }
        face.addView(text(R.string.turn, 12f, MINT), position(72, 22, Gravity.TOP or Gravity.CENTER_HORIZONTAL, 24))
        val body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
        }
        body.addView(
            textLabel(
                table.activeSeat?.name ?: getString(R.string.turn),
                20f,
                IVORY,
            ),
        )
        face.addView(body, FrameLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT, Gravity.CENTER).apply {
            setMargins(dp(40), dp(36), dp(40), dp(56))
        })
        val done = button(R.string.done, 11f, GOLD).apply { setOnClickListener { show(Screen.LIFE) } }
        if (companionCanEndTurn()) {
            val end = button(R.string.end_turn, 11f, MINT).apply {
                setOnClickListener { companionAdjust("turn", 1) }
            }
            face.addView(chipRow(done, end), bottomRowParams(28))
        } else {
            face.addView(done, position(72, 30, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL, 28))
        }
    }

    private fun drawCompanionWheel() {
        wheelSlot = 0
        addWheel(R.drawable.ic_action_chance, R.string.chance, Gravity.TOP or Gravity.START, 32) { show(Screen.CHANCE) }
        addWheel(R.drawable.ic_action_settings, R.string.settings, Gravity.TOP or Gravity.END, 32) { openSettings(Screen.WHEEL) }
        addWheel(R.drawable.ic_action_commander, R.string.commander, Gravity.START or Gravity.CENTER_VERTICAL, 16) { show(Screen.COMMANDER) }
        addWheel(R.drawable.ic_action_counters, R.string.counters, Gravity.END or Gravity.CENTER_VERTICAL, 16) { show(Screen.COUNTER) }
        if (companionTable()?.trackTurns == true) {
            addWheel(R.drawable.ic_action_turn, R.string.turn, Gravity.BOTTOM or Gravity.START, 32) { show(Screen.TURN) }
        } else {
            addWheel(R.drawable.ic_action_pod, R.string.pod, Gravity.BOTTOM or Gravity.START, 32) { show(Screen.POD) }
        }
        addWheel(R.drawable.ic_action_solo, R.string.standalone, Gravity.BOTTOM or Gravity.END, 32) { leaveCompanion() }
        val companionLife = companionSeat()?.life ?: 0
        if (companionLife <= 0) {
            val center = skullMark { show(Screen.LIFE) }
            face.addView(center, FrameLayout.LayoutParams(dp(56), dp(56), Gravity.CENTER))
        } else {
            val center = buttonLabel(getString(R.string.life_number, companionLife), 20f, IVORY).apply {
                setOnClickListener { show(Screen.LIFE) }
            }
            face.addView(center, FrameLayout.LayoutParams(dp(56), dp(56), Gravity.CENTER))
        }
    }

    private fun drawCompanionPod() {
        val table = companionTable()
        val selectedId = companionSeat()?.playerId
        val rows = table?.seats.orEmpty().map { seat ->
            val ko = seat.eliminated || seat.life <= 0
            val selected = seat.playerId == selectedId
            podPlayerRow(
                name = seat.name,
                life = seat.life.toString(),
                color = when {
                    selected -> MINT
                    ko -> CORAL
                    else -> IVORY
                },
                dimmed = ko && !selected,
            ) {
                companionViewId = seat.playerId
                persistCompanion()
                show(Screen.LIFE)
            }
        }
        val done = button(R.string.done, 12f, GOLD).apply { setOnClickListener { show(Screen.LIFE) } }
        drawPodList(rows, listOf(done))
    }

    private fun drawPodList(rows: List<View>, actions: List<View>) {
        val body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(24), dp(28), dp(24), dp(88))
        }
        body.addView(
            text(R.string.pod, 12f, MINT),
            LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply {
                bottomMargin = dp(4)
            },
        )
        rows.forEach { row ->
            body.addView(
                row,
                LinearLayout.LayoutParams(MATCH_PARENT, dp(34)).apply {
                    topMargin = dp(2)
                    bottomMargin = dp(2)
                },
            )
        }
        if (actions.isNotEmpty()) {
            val footer = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER
            }
            actions.forEach { action ->
                action.minimumWidth = dp(64)
                action.setPadding(dp(10), 0, dp(10), 0)
                footer.addView(
                    action,
                    LinearLayout.LayoutParams(WRAP_CONTENT, dp(32)).apply {
                        marginStart = dp(4)
                        marginEnd = dp(4)
                    },
                )
            }
            body.addView(
                footer,
                LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply {
                    topMargin = dp(14)
                },
            )
        }
        val scroll = object : ScrollView(this) {
            override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {
                super.onLayout(changed, l, t, r, b)
                if (scrollY != podScrollY) scrollTo(0, podScrollY)
                fadePodList(this, body)
            }
        }.apply {
            isFillViewport = true
            clipToPadding = false
            overScrollMode = View.OVER_SCROLL_NEVER
            addView(body)
            setOnTouchListener { _, event ->
                podTouching = event.actionMasked != MotionEvent.ACTION_UP &&
                    event.actionMasked != MotionEvent.ACTION_CANCEL
                if (!podTouching) schedulePodSnap(this, body)
                false
            }
            setOnScrollChangeListener { _, _, y, _, _ ->
                podScrollY = y
                fadePodList(this, body)
                if (!podTouching) schedulePodSnap(this, body)
            }
            post {
                scrollTo(0, podScrollY)
                fadePodList(this, body)
            }
        }
        podScroll = scroll
        face.addView(scroll, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
    }

    private fun fadePodList(scroll: ScrollView, body: View) {
        val group = body as? LinearLayout ?: return
        val height = scroll.height
        if (height <= 0) return
        val fade = dp(42).toFloat()
        val scrollY = scroll.scrollY
        for (i in 0 until group.childCount) {
            val child = group.getChildAt(i)
            val base = (child.tag as? Float) ?: child.alpha.also { child.tag = it }
            val top = (child.top - scrollY).toFloat()
            val bottom = (child.bottom - scrollY).toFloat()
            val topFactor = (bottom / fade).coerceIn(0f, 1f)
            val bottomFactor = ((height - top) / fade).coerceIn(0f, 1f)
            val visible = min(topFactor, bottomFactor)
            val eased = visible * visible * (3f - 2f * visible)
            child.alpha = base * eased
            val scale = 0.9f + 0.1f * eased
            child.scaleX = scale
            child.scaleY = scale
        }
    }

    private fun schedulePodSnap(scroll: ScrollView, body: View) {
        clearPodSnap()
        val snap = Runnable {
            if (podScroll !== scroll || podTouching) return@Runnable
            snapPodList(scroll, body)
        }
        podSnap = snap
        clock.postDelayed(snap, 90)
    }

    private fun snapPodList(scroll: ScrollView, body: View) {
        val group = body as? LinearLayout ?: return
        val maxY = (group.height - scroll.height).coerceAtLeast(0)
        if (maxY == 0) return
        val inset = dp(28)
        val targets = linkedSetOf(0, maxY)
        for (i in 0 until group.childCount) {
            val child = group.getChildAt(i)
            targets.add((child.top - inset).coerceIn(0, maxY))
        }
        val current = scroll.scrollY
        val nearest = targets.minBy { abs(it - current) }
        if (abs(nearest - current) > dp(2)) scroll.smoothScrollTo(0, nearest)
    }

    private fun clearPodSnap() {
        podSnap?.let { clock.removeCallbacks(it) }
        podSnap = null
    }

    private fun podPlayerRow(
        name: String,
        life: String,
        color: Int,
        dimmed: Boolean,
        action: () -> Unit,
    ): View {
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(16), 0, dp(16), 0)
            alpha = if (dimmed) 0.7f else 1f
            tag = alpha
            setOnClickListener { action() }
            styleButtonBackground(this)
        }
        val nameView = textLabel(name, 14f, color).apply {
            gravity = Gravity.START or Gravity.CENTER_VERTICAL
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
        }
        val lifeView = textLabel(life, 16f, color).apply {
            gravity = Gravity.END or Gravity.CENTER_VERTICAL
        }
        row.addView(nameView, LinearLayout.LayoutParams(0, MATCH_PARENT, 1f))
        row.addView(lifeView, LinearLayout.LayoutParams(WRAP_CONTENT, MATCH_PARENT).apply {
            marginStart = dp(8)
        })
        return row
    }

    private fun drawCompanionMetric(
        label: String,
        value: Int,
        subtitle: String,
        lethal: Boolean,
        adjust: (Int) -> Unit,
    ) {
        val title = buttonLabel(label, 12f, MINT).apply { setOnClickListener { show(Screen.LIFE) } }
        face.addView(title, position(88, 28, Gravity.TOP or Gravity.CENTER_HORIZONTAL, 28))
        placeCenter(metricValue(value, lethal))
        face.addView(textLabel(if (companionCanEdit()) subtitle else getString(R.string.read_only), 11f, GOLD), position(120, 20, Gravity.CENTER_HORIZONTAL or Gravity.BOTTOM, 56))
        if (companionCanEdit()) {
            addStep(-1, Gravity.START, adjust)
            addStep(1, Gravity.END, adjust)
        }
        val done = button(R.string.done, 11f, MINT).apply { setOnClickListener { show(Screen.LIFE) } }
        face.addView(done, position(72, 30, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL, 28))
    }

    private fun drawCompanionCommander() {
        val table = companionTable()
        val seat = companionSeat()
        if (table == null || seat == null) {
            emptyState(R.string.commander, R.string.waiting_phone)
            return
        }
        val sources = table.seats.filter { it.playerId != seat.playerId }
        if (sources.isEmpty()) {
            emptyState(R.string.commander, R.string.no_source)
            return
        }
        if (companionSource == null || sources.none { it.playerId == companionSource }) {
            companionSource = sources.first().playerId
            companionPartner = false
        }
        val source = sources.first { it.playerId == companionSource }
        val damage = if (companionPartner) {
            seat.partnerDamageFrom[source.playerId] ?: 0
        } else {
            seat.commanderDamageFrom[source.playerId] ?: 0
        }
        val title = buttonLabel(source.name, 12f, GOLD).apply {
            setOnClickListener {
                val index = sources.indexOfFirst { it.playerId == companionSource }
                companionSource = sources[(index + 1) % sources.size].playerId
                companionPartner = false
                render()
            }
        }
        val top = mutableListOf<View>(title)
        if (source.hasPartner) {
            top.add(button(R.string.partner_a, 12f, if (!companionPartner) MINT else IVORY).apply {
                setOnClickListener { companionPartner = false; render() }
            })
            top.add(button(R.string.partner_b, 12f, if (companionPartner) MINT else IVORY).apply {
                setOnClickListener { companionPartner = true; render() }
            })
        }
        face.addView(chipRow(*top.toTypedArray()), topRowParams(24))
        placeCenter(metricValue(damage, damage >= Match.COMMANDER_KO), height = 72)
        face.addView(textLabel(getString(R.string.commander_of), 11f, GOLD), position(80, 18, Gravity.CENTER_HORIZONTAL or Gravity.BOTTOM, 58))
        if (companionCanEdit()) {
            addStep(-1, Gravity.START) { companionAdjust("cmd", -1, fromPlayerId = companionSource, partner = companionPartner) }
            addStep(1, Gravity.END) { companionAdjust("cmd", 1, fromPlayerId = companionSource, partner = companionPartner) }
        }
        val done = button(R.string.done, 11f, MINT).apply { setOnClickListener { show(Screen.LIFE) } }
        face.addView(done, position(72, 30, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL, 28))
    }

    private fun drawCompanionCounter() {
        val seat = companionSeat()
        val keys = companionCounterKeys()
        if (companionCounter !in keys) companionCounter = keys.first()
        val poisonPage = companionCounter == "poison"
        val title = buttonLabel(
            if (poisonPage) getString(R.string.poison) else if (companionCounter == "rad") getString(R.string.radiation) else companionCounter,
            12f,
            MINT,
        ).apply {
            setOnClickListener {
                companionCounter = keys[(keys.indexOf(companionCounter) + 1) % keys.size]
                render()
            }
            setOnLongClickListener {
                counterPickerOpen = true
                render()
                true
            }
        }
        face.addView(title, position(96, 28, Gravity.TOP or Gravity.CENTER_HORIZONTAL, 28))
        if (poisonPage) {
            val poison = seat?.poison ?: 0
            placeCenter(metricValue(poison, poison >= Match.POISON_KO))
            face.addView(
                textLabel(getString(R.string.poison_of), 11f, GOLD),
                position(120, 20, Gravity.CENTER_HORIZONTAL or Gravity.BOTTOM, 56),
            )
            if (companionCanEdit()) {
                addStep(-1, Gravity.START) { companionAdjust("poison", -1) }
                addStep(1, Gravity.END) { companionAdjust("poison", 1) }
            }
        } else {
            placeCenter(metricValue(seat?.counters?.get(companionCounter) ?: 0, false))
            if (companionCanEdit()) {
                addStep(-1, Gravity.START) { companionAdjust("counter", -1, counter = companionCounter) }
                addStep(1, Gravity.END) { companionAdjust("counter", 1, counter = companionCounter) }
            }
        }
        val done = button(R.string.done, 11f, MINT).apply { setOnClickListener { show(Screen.LIFE) } }
        face.addView(done, position(72, 30, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL, 28))
    }

    private fun drawCounterOverlay() {
        val scrim = View(this).apply {
            setBackgroundColor(BG)
        }
        face.addView(scrim, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
        val choices = mutableListOf<Pair<String, () -> Unit>>()
        val selected = mutableListOf<Boolean>()
        if (companionMode) {
            companionCounterKeys().forEach { key ->
                choices.add(companionCounterLabel(key) to {
                    companionCounter = key
                    closeCounterPicker()
                    render()
                })
                selected.add(companionCounter == key)
            }
        } else {
            choices.add(getString(R.string.poison) to {
                selectedCounter = -1
                closeCounterPicker()
                render()
            })
            selected.add(selectedCounter < 0)
            for (index in 0 until Match.COUNTER_COUNT) {
                choices.add(getString(counterName(index)) to {
                    selectedCounter = index
                    closeCounterPicker()
                    render()
                })
                selected.add(selectedCounter == index)
            }
        }
        val list = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(18), dp(36), dp(18), dp(36))
        }
        choices.forEachIndexed { index, choice ->
            list.addView(
                counterChoice(choice.first, selected[index], choice.second),
                LinearLayout.LayoutParams(MATCH_PARENT, dp(40)).apply {
                    topMargin = dp(3)
                    bottomMargin = dp(3)
                },
            )
        }
        val scroll = ScrollView(this).apply {
            isFillViewport = true
            addView(list)
            setOnScrollChangeListener { _, _, y, _, _ -> counterPickerScrollY = y }
            post { scrollTo(0, counterPickerScrollY) }
        }
        counterPickerScroll = scroll
        face.addView(scroll, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
    }

    private fun closeCounterPicker() {
        counterPickerOpen = false
        counterPickerScrollY = 0
        counterPickerScroll = null
    }

    private fun counterChoice(label: String, selected: Boolean, action: () -> Unit) =
        buttonLabel(label, 14f, if (selected) MINT else IVORY).apply {
            setOnClickListener { action() }
            maxLines = 1
        }

    private fun companionCounterKeys() =
        listOf("poison", "energy", "experience", "rad", "treasure", "blood", "clue")

    private fun companionCounterLabel(key: String) = when (key) {
        "poison" -> getString(R.string.poison)
        "energy" -> getString(R.string.energy)
        "experience" -> getString(R.string.experience)
        "rad" -> getString(R.string.radiation)
        "treasure" -> getString(R.string.treasure)
        "blood" -> getString(R.string.blood)
        "clue" -> getString(R.string.clue)
        else -> key
    }

    private fun startMatch() {
        match = Match.fresh(setupPlayers, setupLife, setupTurns)
        persist()
        show(Screen.LIFE)
    }

    private fun prepareAttack() {
        attackTargets = BooleanArray(match.playerCount)
        attackFocus = nextOpponent(match.selected)
        if (attackFocus in attackTargets.indices && attackFocus != match.selected) {
            attackTargets[attackFocus] = true
        }
        attackAmount = 3
        attackKind = Match.ATTACK_DAMAGE
        attackPartner = 0
    }

    private fun emptyState(title: Int, message: Int) {
        face.addView(text(title, 12f, MINT), position(96, 24, Gravity.TOP or Gravity.CENTER_HORIZONTAL, 24))
        face.addView(text(message, 12f, IVORY), FrameLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT, Gravity.CENTER).apply {
            setMargins(dp(42), 0, dp(42), 0)
        })
        val done = button(R.string.done, 12f, GOLD).apply { setOnClickListener { show(Screen.LIFE) } }
        face.addView(done, position(72, 32, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL, 22))
    }

    private fun metricValue(value: Int, lethal: Boolean) = TextView(this).apply {
        gravity = Gravity.CENTER
        typeface = Typeface.create("sans-serif-condensed", Typeface.BOLD)
        includeFontPadding = false
        setAutoSizeTextTypeUniformWithConfiguration(16, 48, 1, TypedValue.COMPLEX_UNIT_SP)
        text = getString(R.string.life_number, value)
        setTextColor(if (lethal) CORAL else IVORY)
    }

    private fun addDone() {
        val done = button(R.string.done, 11f, MINT).apply { setOnClickListener { show(Screen.LIFE) } }
        face.addView(done, position(72, 30, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL, 28))
    }

    private fun addWheel(icon: Int, label: Int, gravity: Int, inset: Int, action: () -> Unit) {
        val item = iconButton(icon, label, action)
        face.addView(item, position(44, 44, gravity, inset))
        if (animateWheel) {
            val slot = wheelSlot++
            item.alpha = 0f
            item.scaleX = 0.35f
            item.scaleY = 0.35f
            item.animate()
                .alpha(1f)
                .scaleX(1f)
                .scaleY(1f)
                .setStartDelay(36L * slot)
                .setDuration(180)
                .start()
        }
    }

    private fun iconButton(icon: Int, label: Int, action: () -> Unit) = ImageView(this).apply {
        setImageResource(icon)
        imageTintList = ColorStateList.valueOf(GOLD)
        scaleType = ImageView.ScaleType.CENTER_INSIDE
        setPadding(dp(10), dp(10), dp(10), dp(10))
        contentDescription = getString(label)
        styleIconButton(this)
        setOnClickListener { action() }
    }

    private fun haptic(kind: Int = HapticFeedbackConstants.CLOCK_TICK) {
        face.performHapticFeedback(kind, HapticFeedbackConstants.FLAG_IGNORE_VIEW_SETTING)
    }

    private fun skullMark(action: (() -> Unit)?) = ImageView(this).apply {
        setImageResource(R.drawable.ic_skull)
        imageTintList = ColorStateList.valueOf(IVORY)
        scaleType = ImageView.ScaleType.FIT_CENTER
        contentDescription = getString(R.string.dead)
        if (action != null) setOnClickListener { action() }
    }

    private fun brandMark(size: Int) = ImageView(this).apply {
        setImageResource(R.drawable.life_spark_mark)
        imageTintList = ColorStateList.valueOf(IVORY)
        scaleType = ImageView.ScaleType.FIT_CENTER
        contentDescription = getString(R.string.app_name)
        layoutParams = FrameLayout.LayoutParams(dp(size), dp(size))
    }

    private fun confirmReset() {
        resetConfirmOpen = true
        render()
    }

    private fun ensureSource() {
        if (match.playerCount < 2) return
        if (sourceSeat !in 0 until match.playerCount || sourceSeat == match.selected) {
            sourceSeat = nextOpponent(match.selected)
        }
    }

    private fun nextOpponent(from: Int): Int {
        if (match.playerCount < 2) return from
        var next = (from + 1) % match.playerCount
        if (next == match.selected) next = (next + 1) % match.playerCount
        return next
    }

    private fun cycleLife(direction: Int): Int {
        val values = Match.STARTING_LIFE
        val index = values.indexOf(setupLife).let { if (it < 0) values.indexOf(Match.DEFAULT_LIFE) else it }
        return values[(index + direction + values.size) % values.size]
    }

    private fun stepper(label: Int, value: String, minus: () -> Unit, plus: () -> Unit): View {
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            setPadding(0, dp(4), 0, dp(4))
        }
        row.addView(button(R.string.minus, 16f, CORAL).apply { setOnClickListener { minus() } },
            LinearLayout.LayoutParams(dp(32), dp(32)))
        val mid = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
        }
        mid.addView(text(label, 11f, GOLD))
        mid.addView(TextView(this).apply {
            text = value
            setTextColor(IVORY)
            textSize = 16f
            gravity = Gravity.CENTER
            typeface = Typeface.DEFAULT_BOLD
            includeFontPadding = false
        })
        row.addView(mid, LinearLayout.LayoutParams(dp(64), WRAP_CONTENT))
        row.addView(button(R.string.plus, 16f, MINT).apply { setOnClickListener { plus() } },
            LinearLayout.LayoutParams(dp(32), dp(32)))
        return row
    }

    private fun addStep(direction: Int, edge: Int, preview: Boolean = false, adjust: (Int) -> Unit) {
        val plus = direction > 0
        val step = button(
            if (plus) R.string.plus else R.string.minus, 28f, if (plus) MINT else CORAL
        ).apply {
            contentDescription = getString(if (plus) R.string.increase else R.string.decrease)
            setOnClickListener {
                haptic()
                if (preview) adjust(direction) else change { adjust(direction) }
            }
            setOnLongClickListener {
                haptic(HapticFeedbackConstants.LONG_PRESS)
                if (preview) adjust(direction * 5) else change { adjust(direction * 5) }
                true
            }
        }
        face.addView(step, position(44, 44, edge or Gravity.CENTER_VERTICAL, 22))
    }

    private fun addStep(direction: Int, edge: Int, adjust: (Int) -> Unit) =
        addStep(direction, edge, false, adjust)

    private fun seatName(index: Int) =
        if (index == 0) getString(R.string.you) else getString(R.string.player_n, index + 1)

    private fun dp(value: Int) = (value * resources.displayMetrics.density).roundToInt()

    private fun placeCenter(view: View, width: Int = 132, height: Int = 92, yOffset: Int = 0) {
        face.addView(view, FrameLayout.LayoutParams(dp(width), dp(height), Gravity.CENTER).apply {
            topMargin = dp(yOffset)
        })
    }

    private fun topRowParams(top: Int) =
        FrameLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT, Gravity.TOP or Gravity.CENTER_HORIZONTAL).apply {
            topMargin = dp(top)
        }

    private fun position(w: Int, h: Int, gravity: Int, inset: Int) =
        FrameLayout.LayoutParams(dp(w), dp(h), gravity).apply {
            val margin = dp(inset)
            setMargins(margin, margin, margin, margin)
        }

    private fun chipRow(vararg views: View): LinearLayout {
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }
        views.forEach { view ->
            view.minimumWidth = dp(42)
            view.setPadding(dp(6), 0, dp(6), 0)
            if (view is TextView) view.maxLines = 1
            row.addView(view, LinearLayout.LayoutParams(WRAP_CONTENT, dp(26)).apply {
                marginStart = dp(2)
                marginEnd = dp(2)
            })
        }
        return row
    }

    private fun bottomRowParams(bottom: Int) =
        FrameLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply {
            bottomMargin = dp(bottom)
        }

    private fun text(label: Int, size: Float, color: Int) = TextView(this).apply {
        setText(label)
        setTextColor(color)
        textSize = size
        gravity = Gravity.CENTER
        typeface = Typeface.DEFAULT_BOLD
    }

    private fun textLabel(label: String, size: Float, color: Int) = TextView(this).apply {
        text = label
        setTextColor(color)
        textSize = size
        gravity = Gravity.CENTER
        typeface = Typeface.DEFAULT_BOLD
    }

    private fun button(label: Int, size: Float, color: Int) = text(label, size, color).apply {
        styleButton(this)
    }

    private fun buttonLabel(label: String, size: Float, color: Int) = TextView(this).apply {
        text = label
        setTextColor(color)
        textSize = size
        gravity = Gravity.CENTER
        typeface = Typeface.DEFAULT_BOLD
        styleButton(this)
    }

    private fun styleButton(view: TextView) {
        styleButtonBackground(view)
    }

    private fun styleButtonBackground(view: View) {
        val surface = GradientDrawable().apply {
            cornerRadius = dp(24).toFloat()
            setColor(SURFACE)
            setStroke(dp(1), BORDER)
        }
        view.background = RippleDrawable(ColorStateList.valueOf(0x44ffffff), surface, null)
    }

    private fun styleIconButton(view: ImageView) {
        val surface = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(SURFACE)
            setStroke(dp(1), BORDER)
        }
        view.background = RippleDrawable(ColorStateList.valueOf(0x44ffffff), surface, null)
    }

    private fun drawChance() {
        val title = buttonLabel(chanceLabel(), 12f, MINT).apply {
            contentDescription = getString(R.string.tap_to_change)
            setOnClickListener {
                cycleChance(1)
                render()
            }
        }
        face.addView(title, position(88, 28, Gravity.TOP or Gravity.CENTER_HORIZONTAL, 28))
        val result = TextView(this).apply {
            gravity = Gravity.CENTER
            typeface = Typeface.create("sans-serif-condensed", Typeface.BOLD)
            includeFontPadding = false
            maxLines = 1
            setAutoSizeTextTypeUniformWithConfiguration(16, 42, 1, TypedValue.COMPLEX_UNIT_SP)
            text = chanceResult ?: "—"
            contentDescription = getString(if (chanceMode == 0) R.string.tap_to_flip else R.string.tap_to_roll)
            setTextColor(IVORY)
            setOnClickListener { rollChance() }
        }
        placeCenter(result)
        face.addView(
            text(if (chanceMode == 0) R.string.tap_to_flip else R.string.tap_to_roll, 11f, GOLD),
            position(120, 20, Gravity.CENTER_HORIZONTAL or Gravity.BOTTOM, 56),
        )
        val roll = button(if (chanceMode == 0) R.string.flip else R.string.roll, 12f, MINT).apply {
            setOnClickListener { rollChance() }
        }
        face.addView(roll, position(76, 30, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL, 28))
    }

    private fun chanceLabel() =
        if (chanceMode == 0) getString(R.string.coin) else getString(R.string.die_n, chanceMode)

    private fun cycleChance(delta: Int) {
        val modes = intArrayOf(0, 4, 6, 8, 10, 12, 20)
        val index = modes.indexOf(chanceMode).let { if (it < 0) modes.lastIndex else it }
        chanceMode = modes[(index + delta).mod(modes.size)]
        chanceResult = null
    }

    private fun rollChance() {
        chanceResult = if (chanceMode == 0) {
            getString(if (Random.nextBoolean()) R.string.heads else R.string.tails)
        } else {
            Random.nextInt(1, chanceMode + 1).toString()
        }
        haptic()
        render()
    }

    private fun openSettings(from: Screen) {
        settingsReturn = from
        show(Screen.SETTINGS)
    }

    private fun drawSettings() {
        val body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(34), dp(18), dp(34), dp(22))
        }
        body.addView(text(R.string.settings, 12f, MINT), LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply {
            bottomMargin = dp(4)
        })
        body.addView(settingRow(R.string.language, localeLabel(WearPrefs.locale(this))) {
            val next = WearPrefs.cycle(WearPrefs.locales, WearPrefs.locale(this))
            store.edit().putString("locale", next).putBoolean("resume_settings", true).apply()
            recreate()
        })
        body.addView(settingRow(R.string.theme, themeLabel(WearPrefs.theme(this))) {
            val next = WearPrefs.cycle(WearPrefs.themes, WearPrefs.theme(this))
            store.edit().putString("theme", next).apply()
            palette = WearTheme.of(next)
            render()
        })
        body.addView(settingRow(R.string.background, backgroundLabel(WearPrefs.background(this))) {
            val next = WearPrefs.cycle(WearPrefs.backgrounds, WearPrefs.background(this))
            store.edit().putString("background", next).apply()
            render()
        })
        if (WearPrefs.background(this) == WearPrefs.BACKGROUND_COMMANDER && commanderArtUrl() == null) {
            body.addView(
                text(R.string.commander_art_table, 10f, GOLD).apply { maxLines = 3 },
                LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply {
                    topMargin = dp(4)
                    bottomMargin = dp(4)
                },
            )
        }
        val done = button(R.string.done, 12f, MINT).apply {
            setOnClickListener { show(settingsReturn) }
        }
        body.addView(done, LinearLayout.LayoutParams(dp(84), dp(28)).apply {
            topMargin = dp(4)
        })
        val scroll = ScrollView(this).apply {
            isFillViewport = true
            addView(body)
            setOnScrollChangeListener { _, _, y, _, _ -> settingsScrollY = y }
            post { scrollTo(0, settingsScrollY) }
        }
        settingsScroll = scroll
        face.addView(scroll, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
    }

    private fun settingRow(title: Int, value: String, action: () -> Unit): View {
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(8), dp(2), dp(8), dp(2))
            contentDescription = getString(R.string.tap_to_change)
            styleRow(this)
            setOnClickListener { action() }
        }
        row.addView(text(title, 11f, GOLD))
        row.addView(textLabel(value, 13f, IVORY))
        return row.apply {
            layoutParams = LinearLayout.LayoutParams(dp(132), WRAP_CONTENT).apply {
                topMargin = dp(2)
                bottomMargin = dp(2)
            }
        }
    }

    private fun styleRow(view: View) {
        val surface = GradientDrawable().apply {
            cornerRadius = dp(18).toFloat()
            setColor(SURFACE)
            setStroke(dp(1), BORDER)
        }
        view.background = RippleDrawable(ColorStateList.valueOf(0x44ffffff), surface, null)
    }

    private fun localeLabel(code: String) = getString(
        when (code) {
            "en" -> R.string.language_en
            "es" -> R.string.language_es
            "pt_BR" -> R.string.language_pt_BR
            "fr" -> R.string.language_fr
            "de" -> R.string.language_de
            "ja" -> R.string.language_ja
            else -> R.string.language_system
        },
    )

    private fun themeLabel(code: String) = getString(
        when (code) {
            WearPrefs.THEME_VIOLET -> R.string.theme_violet
            WearPrefs.THEME_CRIMSON -> R.string.theme_crimson
            else -> R.string.theme_slate
        },
    )

    private fun backgroundLabel(code: String) = getString(
        when (code) {
            WearPrefs.BACKGROUND_COMMANDER -> R.string.background_commander
            WearPrefs.BACKGROUND_BLOOD -> R.string.background_blood
            else -> R.string.background_plain
        },
    )

    private fun playLife(): Int =
        if (companionMode) {
            companionSeat()?.life ?: companionTable()?.startingLife ?: Match.DEFAULT_LIFE
        } else {
            match.life
        }

    private fun playStartingLife(): Int =
        if (companionMode) companionTable()?.startingLife ?: Match.DEFAULT_LIFE else match.startingLife

    private fun playLethal(): Boolean = if (companionMode) {
        val seat = companionSeat()
        seat != null && (seat.eliminated || seat.life <= 0)
    } else {
        match.lethal
    }

    private fun commanderArtUrl(): String? {
        if (!companionMode) return null
        return companionSeat()?.cardArtUrl
    }

    private fun ensureCommanderArt() {
        val url = commanderArtUrl() ?: return
        if (url == commanderArtUrl && commanderArt != null) return
        if (url != commanderArtUrl) {
            commanderArt = null
            commanderArtUrl = null
        }
        if (url == commanderArtLoading) return
        if (!url.startsWith("https://") && !url.startsWith("http://")) return
        commanderArtLoading = url
        io.execute {
            val bitmap = downloadArt(url)
            clock.post {
                if (commanderArtLoading != url) return@post
                commanderArtLoading = null
                if (bitmap != null) {
                    commanderArt = bitmap
                    commanderArtUrl = url
                    if (WearPrefs.background(this) == WearPrefs.BACKGROUND_COMMANDER) face.invalidate()
                }
            }
        }
    }

    private fun syncBloodMotion() {
        val want = !ambient &&
            screen != Screen.AMBIENT &&
            WearPrefs.background(this) == WearPrefs.BACKGROUND_BLOOD
        if (want) startBloodMotion() else stopBloodMotion()
    }

    private fun startBloodMotion() {
        if (bloodSensorOn) return
        val sensor = sensors.getDefaultSensor(Sensor.TYPE_GRAVITY)
            ?: sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
            ?: return
        sensors.registerListener(bloodListener, sensor, SensorManager.SENSOR_DELAY_GAME)
        bloodSensorOn = true
    }

    private fun stopBloodMotion() {
        if (!bloodSensorOn) return
        sensors.unregisterListener(bloodListener)
        bloodSensorOn = false
    }

    private fun downloadArt(url: String): Bitmap? {
        var connection: HttpURLConnection? = null
        return try {
            connection = (URL(url).openConnection() as HttpURLConnection).apply {
                connectTimeout = 8000
                readTimeout = 8000
                instanceFollowRedirects = true
            }
            connection.inputStream.use { BitmapFactory.decodeStream(it) }
        } catch (_: Exception) {
            null
        } finally {
            connection?.disconnect()
        }
    }

    private inner class OrbitFace : FrameLayout(this@OrbitActivity) {
        private val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            strokeWidth = dp(2).toFloat()
        }
        private val fill = Paint(Paint.ANTI_ALIAS_FLAG)
        private val artPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        private val bloodPath = Path()
        private val bubblePaint = Paint(Paint.ANTI_ALIAS_FLAG)
        private var bloodLevel = 1f

        init {
            setBackgroundColor(BG)
            setWillNotDraw(false)
        }

        override fun onDraw(canvas: Canvas) {
            drawBackdrop(canvas)
            super.onDraw(canvas)
            if (screen != Screen.LIFE) return
            if (companionMode) {
                val table = companionTable()
                val seat = companionSeat()
                if (table == null || !table.sharing || !table.started || seat == null) return
            }
            val r = minOf(width, height) / 2f - dp(18)
            val start = playStartingLife().coerceAtLeast(1)
            val progress = (playLife().toFloat() / start).coerceIn(0f, 1f)
            canvas.save()
            canvas.translate(width / 2f, height / 2f)
            ring.color = RING_TRACK
            canvas.drawArc(-r, -r, r, r, 135f, 270f, false, ring)
            ring.color = if (playLethal()) CORAL else MINT
            canvas.drawArc(-r, -r, r, r, 135f, 270f * progress, false, ring)
            canvas.restore()
        }

        private fun drawBackdrop(canvas: Canvas) {
            if (screen == Screen.AMBIENT) {
                canvas.drawColor(AMBIENT_BG)
                return
            }
            when (WearPrefs.background(this@OrbitActivity)) {
                WearPrefs.BACKGROUND_BLOOD -> drawBlood(canvas)
                WearPrefs.BACKGROUND_COMMANDER -> drawCommander(canvas)
                else -> canvas.drawColor(BG)
            }
        }

        private fun drawBlood(canvas: Canvas) {
            canvas.drawColor(BG)
            val start = playStartingLife().coerceAtLeast(1)
            val target = (playLife().toFloat() / start).coerceIn(0f, 1f)
            if (abs(bloodLevel - target) > 0.004f) {
                bloodLevel += (target - bloodLevel) * 0.22f
            } else {
                bloodLevel = target
            }
            val mid = height * (1f - bloodLevel)
            val slope = bloodMotion.tilt * height * 0.24f
            val waveAmp = dp(2) + bloodMotion.motion * dp(2)
            bloodMotion.step(bloodLevel >= 0.92f, width, height, mid)
            if (bloodLevel > 0.01f) {
                bloodPath.reset()
                bloodPath.moveTo(0f, surfaceY(0f, mid, slope, waveAmp))
                var x = 8f
                while (x < width) {
                    bloodPath.lineTo(x, surfaceY(x, mid, slope, waveAmp))
                    x += 8f
                }
                bloodPath.lineTo(width.toFloat(), surfaceY(width.toFloat(), mid, slope, waveAmp))
                bloodPath.lineTo(width.toFloat(), height.toFloat())
                bloodPath.lineTo(0f, height.toFloat())
                bloodPath.close()
                fill.color = palette.blood
                canvas.drawPath(bloodPath, fill)
                fill.style = Paint.Style.STROKE
                fill.strokeWidth = dp(3).toFloat()
                fill.color = palette.bloodSurface
                bloodPath.reset()
                bloodPath.moveTo(0f, surfaceY(0f, mid, slope, waveAmp))
                x = 8f
                while (x < width) {
                    bloodPath.lineTo(x, surfaceY(x, mid, slope, waveAmp))
                    x += 8f
                }
                bloodPath.lineTo(width.toFloat(), surfaceY(width.toFloat(), mid, slope, waveAmp))
                canvas.drawPath(bloodPath, fill)
                fill.style = Paint.Style.FILL
                drawBubbles(canvas)
            }
            canvas.drawColor(0x66000000)
            if (abs(bloodLevel - target) > 0.004f || bloodMotion.busy()) {
                postInvalidateOnAnimation()
            }
        }

        private fun surfaceY(x: Float, mid: Float, slope: Float, waveAmp: Float): Float {
            val across = if (width == 0) 0.5f else x / width
            val wave = sin(across * 9.4f + bloodMotion.wave) * waveAmp
            return (mid + (across - 0.5f) * slope * 2f + wave).coerceIn(-dp(10).toFloat(), height + dp(8).toFloat())
        }

        private fun drawBubbles(canvas: Canvas) {
            bloodMotion.bubbles.forEach { bubble ->
                val alpha = (bubble.life * 180).toInt().coerceIn(0, 180)
                bubblePaint.color = (alpha shl 24) or (palette.bloodBubble and 0x00FFFFFF)
                canvas.drawCircle(bubble.x, bubble.y, bubble.r, bubblePaint)
                bubblePaint.color = (alpha / 2 shl 24) or 0x00FFFFFF
                canvas.drawCircle(bubble.x - bubble.r * 0.28f, bubble.y - bubble.r * 0.28f, bubble.r * 0.28f, bubblePaint)
            }
        }

        private fun drawCommander(canvas: Canvas) {
            canvas.drawColor(BG)
            val art = commanderArt
            if (art != null && art.width > 0 && art.height > 0) {
                val scale = max(width.toFloat() / art.width, height.toFloat() / art.height)
                val dw = art.width * scale
                val dh = art.height * scale
                val left = (width - dw) / 2f
                val top = (height - dh) / 2f
                canvas.drawBitmap(art, null, RectF(left, top, left + dw, top + dh), artPaint)
            }
            canvas.drawColor(0x99000000.toInt())
        }
    }

    private class BloodMotion {
        var tilt = 0f
        var motion = 0f
        var wave = 0f
        val bubbles = ArrayList<Bubble>(8)
        private var tiltVel = 0f
        private var targetTilt = 0f
        private var lastGx = 0f
        private var lastGy = 0f
        private var spawnWait = 0

        fun onGravity(gx: Float, gy: Float) {
            motion = (motion * 0.82f + hypot(gx - lastGx, gy - lastGy) * 0.7f).coerceAtMost(3.2f)
            lastGx = gx
            lastGy = gy
            targetTilt = (gx / 9.8f).coerceIn(-0.9f, 0.9f)
        }

        fun step(full: Boolean, width: Int, height: Int, surfaceY: Float) {
            tiltVel += (targetTilt - tilt) * 0.18f
            tiltVel *= 0.82f
            tilt = (tilt + tiltVel).coerceIn(-1f, 1f)
            wave += 0.10f + motion * 0.09f
            motion *= 0.93f
            if (full && motion > 0.16f) {
                spawnWait--
                if (spawnWait <= 0 && bubbles.size < 8 && width > 0 && height > 0) {
                    bubbles.add(
                        Bubble(
                            x = width * (0.22f + Random.nextFloat() * 0.56f),
                            y = height * (0.58f + Random.nextFloat() * 0.30f),
                            r = 3.2f + Random.nextFloat() * 4.4f,
                            drift = (Random.nextFloat() - 0.5f) * 1.4f,
                        ),
                    )
                    spawnWait = 3
                }
            } else if (!full) {
                bubbles.clear()
            }
            val dying = bubbles.iterator()
            while (dying.hasNext()) {
                val bubble = dying.next()
                bubble.y -= 1.5f + bubble.r * 0.18f
                bubble.x += bubble.drift + tilt * 1.8f
                bubble.life -= 0.014f
                if (bubble.life <= 0f || bubble.y < surfaceY + 2f || bubble.x < -8f || bubble.x > width + 8f) {
                    dying.remove()
                }
            }
        }

        fun busy() =
            abs(targetTilt - tilt) > 0.012f ||
                abs(tiltVel) > 0.012f ||
                motion > 0.03f ||
                bubbles.isNotEmpty()
    }

    private class Bubble(
        var x: Float,
        var y: Float,
        val r: Float,
        val drift: Float,
        var life: Float = 1f,
    )

    private enum class Screen {
        SETUP, LIFE, POD, WHEEL, POISON, COMMANDER, COUNTER, ATTACK, TURN, AMBIENT, SETTINGS, CHANCE
    }

    private val BG get() = palette.bg
    private val AMBIENT_BG get() = palette.ambientBg
    private val SURFACE get() = palette.surface
    private val BORDER get() = palette.border
    private val RING_TRACK get() = palette.ringTrack
    private val MINT get() = palette.accent
    private val GOLD get() = palette.emphasis
    private val CORAL get() = palette.danger
    private val IVORY get() = palette.text
}
