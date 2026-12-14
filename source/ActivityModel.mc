import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.ActivityRecording;
import Toybox.Application;
import Toybox.Attention;
import Toybox.FitContributor;
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.UserProfile;
import Toybox.WatchUi;

enum AppState {
    STATE_READY,      // activity selected, timer not started
    STATE_RECORDING,  // timer running
    STATE_PAUSED,     // timer stopped, activity not yet saved
    STATE_SAVED       // finished, summary showing (file written on Done/exit,
                      // or discarded with Delete)
}

// Values of the "activityType" setting.
const TYPE_BREATHWORK = 0;
const TYPE_STRENGTH = 1;
const TYPE_MEDITATION = 2;

// FIT sport / sub-sport values. Numeric so they compile with any SDK and run
// on devices whose API level predates the named constants.
const FIT_SPORT_TRAINING = 10;
const FIT_SUB_SPORT_STRENGTH_TRAINING = 20;
const FIT_SUB_SPORT_BREATHING = 62; // same as the built-in Breathwork activity
// Meditation: Activity.SPORT_MEDITATION (67), generic sub-sport, as on the
// watches with a built-in Meditation activity (Venu 3, Lily 2).
const FIT_SPORT_MEDITATION = 67;
const FIT_SUB_SPORT_GENERIC = 0;

// Developer field ids; must match resources/fit/fitcontributions.xml.
// (Ids 1 and 3 held breath counts in earlier versions; don't reuse them.)
const FIELD_RESP_RATE = 0;
const FIELD_AVG_RESP_RATE = 2;
const FIELD_LAP_RESP_RATE = 4;

// While stopped, the stop menu comes back after this long without input,
// as on the built-in profiles.
const STOP_MENU_IDLE_MS = 10000;
// A stopped activity is saved automatically after this long, as on the
// built-in profiles.
const AUTO_SAVE_MS = 30 * 60 * 1000;
// How long the lap banner stays on screen.
const LAP_ALERT_MS = 4000;
// Start/stop icon flash (green arrow / red square), as on the built-in
// profiles.
const FLASH_MS = 1000;
const FLASH_START = 1;
const FLASH_STOP = 2;
// Green ring around the display after starting or resuming
const START_RING_MS = 2000;
// Averages need some data. (A higher threshold made the summary show
// "-----" for the average next to real Min / Max values when the watch had
// reported a respiration rate for only a few seconds.)
const MIN_AVERAGE_S = 0.5;

function readActivityType() as Number {
    try {
        var value = Application.Properties.getValue("activityType");
        if (value == TYPE_STRENGTH || value == TYPE_MEDITATION) {
            return value as Number;
        }
    } catch (e) {
        // Missing or unreadable setting: the default below
    }
    return TYPE_BREATHWORK;
}

//! Setting label: "Breathwork", "Strength Training" or "Meditation".
function activityTypeName(type as Number) as String {
    if (type == TYPE_STRENGTH) {
        return WatchUi.loadResource(Rez.Strings.TypeStrength) as String;
    } else if (type == TYPE_MEDITATION) {
        return WatchUi.loadResource(Rez.Strings.TypeMeditation) as String;
    }
    return WatchUi.loadResource(Rez.Strings.TypeBreathwork) as String;
}

//! Activity name, matching the built-in profiles: "Breathwork", "Strength"
//! or "Meditation".
function activitySessionName(type as Number) as String {
    if (type == TYPE_STRENGTH) {
        return WatchUi.loadResource(Rez.Strings.NameStrength) as String;
    }
    return activityTypeName(type);
}

//! Owns the recording session, sensors and all live metrics.
class ActivityModel {
    var state as AppState = STATE_READY;
    var activityType as Number;  // set in initialize()

    // Live metrics
    var heartRate as Number or Null = null;
    var respRate as Float or Null = null;
    var stressScore as Number or Null = null;  // 0-100, watch's current stress
    var lapNumber as Number = 1;
    var lapStartMs as Number = 0;     // timer time at the start of the current lap

    // Lap banner
    var lapAlertUntil as Number;  // set in initialize()
    var lapAlertNumber as Number = 0;
    var lapAlertTimeMs as Number = 0;
    var lapAlertTotalMs as Number = 0;

    // Stop menu: whether it is open, and when the stopped data screen was
    // last shown or touched (for the 10 s return to the menu).
    var stopMenuOpen as Boolean = false;

    // Start/stop icon flash
    var flashKind as Number = 0;
    var flashUntil as Number;  // set in initialize()
    var startRingUntil as Number;  // set in initialize()
    private var _flashTimer as Timer.Timer or Null = null;
    private var _menuAfterFlash as Boolean = false;
    var pausedIdleSince as Number = 0;
    private var _pausedAt as Number = 0;

    // Captured when the activity is saved
    var summary as Dictionary or Null = null;
    // Completed laps: [lap number, lap time ms, avg resp rate, avg HR,
    // max HR, calories] (the last four may be null)
    var laps as Array<Array> = [] as Array<Array>;
    // When the timer was first started (for the All Stats title)
    var startMoment as Time.Moment or Null = null;
    // Seconds spent in heart rate zones 1-5 while the timer ran
    var zoneSecs as Array<Float> = [0.0, 0.0, 0.0, 0.0, 0.0] as Array<Float>;
    private var _zones as Array<Number> or Null = null;
    // Lowest and highest respiration rate while the timer ran
    // Screenshot tour (CI builds only, see source/Tour.mc): when frozen the
    // model keeps the values the tour sets instead of reading sensors, and
    // fixedTimerMs / forceBanner pin the timer and the start-banner line.
    var frozen as Boolean = false;
    var fixedTimerMs as Number or Null = null;
    var forceBanner as Number or Null = null;

    var minRespRate as Float or Null = null;
    var maxRespRate as Float or Null = null;

    private var _session as ActivityRecording.Session or Null = null;
    private var _rateField as FitContributor.Field or Null = null;
    private var _avgField as FitContributor.Field or Null = null;
    private var _lapRateField as FitContributor.Field or Null = null;
    private var _timer as Timer.Timer or Null = null;
    private var _lastTickMs as Number = 0;
    // Time-weighted respiration rate totals (rate x seconds, seconds) for
    // the averages, over the whole activity and the current lap.
    private var _rateSum as Float = 0.0;
    private var _rateSecs as Float = 0.0;
    private var _lapRateSum as Float = 0.0;
    private var _lapRateSecs as Float = 0.0;
    private var _lapHrSum as Float = 0.0;
    private var _lapHrSecs as Float = 0.0;
    private var _lapMaxHr as Number or Null = null;
    private var _lapStartCalories as Number = 0;

    function initialize() {
        lapAlertUntil = System.getTimer();  // already expired
        flashUntil = lapAlertUntil;
        startRingUntil = lapAlertUntil;
        activityType = readActivityType();
    }

    function reloadSettings() as Void {
        // The activity type can only change before the session is created.
        if (_session == null) {
            activityType = readActivityType();
        }
    }

    function setActivityType(type as Number) as Void {
        Application.Properties.setValue("activityType", type);
        reloadSettings();
    }

    // ------------------------------------------------------------------
    // Sensors
    // ------------------------------------------------------------------

    function startSensors() as Void {
        // Heart rate is read once a second in onTick (no separate sensor
        // event callback waking the app as well)
        Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<Sensor.SensorType>);
        _lastTickMs = System.getTimer();
        var timer = new Timer.Timer();
        timer.start(method(:onTick), 1000, true);
        _timer = timer;
    }


    //! The watch's own respiration estimate from
    //! Toybox.ActivityMonitor.Info.respirationRate (API 3.3.0+), if present.
    //! Reported to read 4-5 brpm during Breathing-type activities:
    //! https://forums.garmin.com/developer/connect-iq/i/bug-reports/respiration-rate-returning-too-low-values-for-breathing-activity-when-using-connect-iq-api
    private function watchRespRate(info as ActivityMonitor.Info) as Float or Null {
        if (info has :respirationRate) {
            var rate = info.respirationRate;
            if (rate != null && rate > 0) {
                return rate.toFloat();
            }
        }
        return null;
    }

    //! Whether this watch can report stress at all: ActivityMonitor.Info
    //! .stressScore (API 5.0.0+) or the stress history (SensorHistory). On
    //! watches with neither, the data screen drops the STRESS field and
    //! uses the 3-field layout.
    function stressSupported() as Boolean {
        return (ActivityMonitor.Info has :stressScore) || (SensorHistory has :getStressHistory);
    }

    private var _historyStress as Number or Null = null;
    private var _historyReadAt as Number or Null = null;
    const STRESS_HISTORY_MS = 60000;

    //! Newest valid stress history sample, or null. The newest samples are
    //! often empty (the watch can't measure stress while you move, and
    //! fills in a sample only every few minutes), so this looks back past
    //! empty ones instead of taking only the newest.
    private function newestStress() as Number or Null {
        var it = SensorHistory.getStressHistory({ :order => SensorHistory.ORDER_NEWEST_FIRST });
        for (var i = 0; i < 500; i++) {
            var sample = it.next();
            if (sample == null) {
                return null;
            }
            if (sample.data != null) {
                var value = (sample.data as Number or Float).toNumber();
                if (value >= 0 && value <= 100) {
                    return value;
                }
            }
        }
        return null;
    }

    //! Current stress score, 0-100: ActivityMonitor.Info.stressScore where
    //! available, otherwise the newest valid stress history sample (read
    //! once a minute). Always the most recent valid value: an empty reading
    //! keeps the previous one. Null until the watch has had any value.
    private function watchStressScore(info as ActivityMonitor.Info) as Number or Null {
        if (info has :stressScore) {
            var score = info.stressScore;
            if (score != null && score >= 0 && score <= 100) {
                return score;
            }
        }
        if (SensorHistory has :getStressHistory) {
            var now = System.getTimer();
            var last = _historyReadAt;
            if (last == null || now - last >= STRESS_HISTORY_MS || now < last) {
                _historyReadAt = now;
                var newest = newestStress();
                // Keep the last valid value if nothing newer is valid
                if (newest != null) {
                    _historyStress = newest;
                }
            }
            return _historyStress;
        }
        return null;
    }

    //! Call on user input while the stopped data screen is showing.
    function noteInput() as Void {
        pausedIdleSince = System.getTimer();
    }

    function onTick() as Void {
        if (frozen) {
            WatchUi.requestUpdate();
            return;
        }
        var now = System.getTimer();
        if (state == STATE_PAUSED && now - _pausedAt >= AUTO_SAVE_MS) {
            save();
            commitSave();
            System.exit();
        }
        if (state == STATE_PAUSED && !stopMenuOpen && now - pausedIdleSince >= STOP_MENU_IDLE_MS) {
            StopMenu.show();
        }
        // One ActivityMonitor read per tick for respiration and stress
        var monitor = ActivityMonitor.getInfo();
        // Most recent valid stress value: an empty reading keeps the last one
        var stress = watchStressScore(monitor);
        if (stress != null) {
            stressScore = stress;
        }
        var dt = (now - _lastTickMs) / 1000.0;
        _lastTickMs = now;
        if (dt < 0.0 || dt > 5.0) {
            dt = 1.0;
        }

        // Respiration rate comes from the watch's own estimate
        // (ActivityMonitor.Info.respirationRate).
        respRate = watchRespRate(monitor);

        if (state != STATE_RECORDING) {
            var sensor = Sensor.getInfo();
            heartRate = sensor.heartRate;
        }
        if (state == STATE_RECORDING) {
            accumulateHeartRate(dt);
            var rate = respRate;
            if (rate != null) {
                _rateSum += rate * dt;
                _rateSecs += dt;
                if (minRespRate == null || rate < minRespRate) {
                    minRespRate = rate;
                }
                if (maxRespRate == null || rate > maxRespRate) {
                    maxRespRate = rate;
                }
                _lapRateSum += rate * dt;
                _lapRateSecs += dt;
            }
            var info = Activity.getActivityInfo();
            if (info != null && info.currentHeartRate != null) {
                heartRate = info.currentHeartRate;
            }
            updateFitFields();
        }
        requestUpdateIfChanged();
    }

    // Redrawing costs power, so the tick only redraws when a live screen
    // (the data screen or the stop menu, see liveView) would look
    // different: a new value, the timer's next second, a banner line or
    // header changing, or a flash / lap banner / ring starting or ending.
    // Button presses redraw on their own.
    var liveView as Boolean = false;
    private var _lastSignature as Number = -1;

    private function requestUpdateIfChanged() as Void {
        if (!liveView) {
            _lastSignature = -1;
            return;
        }
        var sig = signature();
        if (sig != _lastSignature) {
            _lastSignature = sig;
            WatchUi.requestUpdate();
        }
    }

    private function signature() as Number {
        var sig = state;
        sig = sig * 31 + timerMs() / 1000;
        sig = sig * 31 + (respRate == null ? -1 : (respRate as Float).toNumber());
        sig = sig * 31 + (stressScore == null ? -1 : stressScore as Number);
        sig = sig * 31 + (heartRate == null ? -1 : heartRate as Number);
        sig = sig * 31 + DrawUtil.phase(3000, 4);  // banner lines, stop menu header
        sig = sig * 4 + (DrawUtil.before(lapAlertUntil) ? 1 : 0) + (DrawUtil.before(flashUntil) ? 2 : 0);
        sig = sig * 2 + (DrawUtil.before(startRingUntil) ? 1 : 0);
        if (state == STATE_READY) {
            // Heart icon flashing while searching; battery level
            if (!hasHeartRate()) {
                sig = sig * 2 + DrawUtil.phase(1000, 2);
            }
            sig = sig * 101 + System.getSystemStats().battery.toNumber();
        }
        return sig;
    }

    //! The user's heart rate zones: [zone 1 min, zone 1-5 max]. Falls back
    //! to Garmin's default zones (50/60/70/80/90/100% of max heart rate,
    //! max = 220 - age, or 185 if the birth year is unknown) when the
    //! device has none, e.g. in the simulator.
    private function loadHeartRateZones() as Array<Number> {
        try {
            var zones = UserProfile.getHeartRateZones(UserProfile.getCurrentSport());
            if (zones != null && zones.size() >= 6 && zones[5] > zones[0] && zones[0] > 0) {
                return zones;
            }
        } catch (e) {
        }
        var maxHr = 185;
        try {
            var birthYear = UserProfile.getProfile().birthYear;
            if (birthYear != null) {
                var year = Gregorian.info(Time.now(), Time.FORMAT_SHORT).year as Number;
                maxHr = 220 - (year - birthYear);
            }
        } catch (e) {
        }
        if (maxHr < 120) {
            maxHr = 120;
        } else if (maxHr > 220) {
            maxHr = 220;
        }
        return [maxHr * 50 / 100, maxHr * 60 / 100, maxHr * 70 / 100, maxHr * 80 / 100,
            maxHr * 90 / 100, maxHr] as Array<Number>;
    }

    //! Lap average heart rate and time in zones, while the timer runs.
    private function accumulateHeartRate(dt as Float) as Void {
        var hr = heartRate;
        if (hr == null || hr <= 0) {
            return;
        }
        _lapHrSum += hr * dt;
        _lapHrSecs += dt;
        if (_lapMaxHr == null || hr > _lapMaxHr) {
            _lapMaxHr = hr;
        }
        var zones = _zones;
        if (zones == null || hr < zones[0]) {
            return;
        }
        for (var i = 1; i <= 5; i++) {
            if (hr <= zones[i] || i == 5) {
                zoneSecs[i - 1] = zoneSecs[i - 1] + dt;
                return;
            }
        }
    }

    private function currentCalories() as Number {
        var info = Activity.getActivityInfo();
        return (info != null && info.calories != null) ? info.calories as Number : 0;
    }

    //! The finished lap's entry for the Laps screens.
    private function lapRecord(timeMs as Number) as Array {
        return [lapNumber, timeMs, lapAverageRespRate(), lapAverageHeartRate(), _lapMaxHr,
            currentCalories() - _lapStartCalories];
    }

    function lapAverageHeartRate() as Number or Null {
        return _lapHrSecs >= 1.0 ? (_lapHrSum / _lapHrSecs + 0.5).toNumber() : null;
    }

    function hasHeartRate() as Boolean {
        return heartRate != null && heartRate > 0;
    }

    // ------------------------------------------------------------------
    // Derived values
    // ------------------------------------------------------------------

    function timerMs() as Number {
        var fixed = fixedTimerMs;
        if (fixed != null) {
            return fixed;
        }
        var info = Activity.getActivityInfo();
        if (info != null && info.timerTime != null) {
            return info.timerTime as Number;
        }
        return 0;
    }

    function lapTimeMs() as Number {
        return timerMs() - lapStartMs;
    }

    //! Time-weighted average respiration rate, or null with too little data.
    private function average(sum as Float, secs as Float) as Float or Null {
        return secs >= MIN_AVERAGE_S ? sum / secs : null;
    }

    function averageRespRate() as Float or Null {
        return average(_rateSum, _rateSecs);
    }

    function lapAverageRespRate() as Float or Null {
        return average(_lapRateSum, _lapRateSecs);
    }

    // ------------------------------------------------------------------
    // Session control
    // ------------------------------------------------------------------

    function start() as Void {
        var session = _session;
        if (session == null) {
            startMoment = Time.now();
            _zones = loadHeartRateZones();
            activityType = readActivityType();
            var sport = FIT_SPORT_TRAINING;
            var subSport = FIT_SUB_SPORT_BREATHING;
            if (activityType == TYPE_STRENGTH) {
                subSport = FIT_SUB_SPORT_STRENGTH_TRAINING;
            } else if (activityType == TYPE_MEDITATION) {
                sport = FIT_SPORT_MEDITATION;
                subSport = FIT_SUB_SPORT_GENERIC;
            }
            session = ActivityRecording.createSession({
                :name => activitySessionName(activityType),
                :sport => sport as Activity.Sport,
                :subSport => subSport as Activity.SubSport
            });
            _session = session;
            createFields(session);
        }
        session.start();
        state = STATE_RECORDING;
        alert(Attention.TONE_START);
        flash(FLASH_START, false);
    }

    //! Stop the timer: flash the red square, then open the stop menu.
    function pause() as Void {
        var session = _session;
        if (session != null && session.isRecording()) {
            updateFitFields();
            session.stop();
        }
        state = STATE_PAUSED;
        alert(Attention.TONE_STOP);
        // The menu opens when the flash ends; keep the 10 s idle check from
        // opening it first.
        stopMenuOpen = true;
        pausedIdleSince = System.getTimer();
        _pausedAt = pausedIdleSince;
        flash(FLASH_STOP, true);
    }

    function resume() as Void {
        var session = _session;
        if (session != null && !session.isRecording()) {
            session.start();
        }
        state = STATE_RECORDING;
        alert(Attention.TONE_START);
        flash(FLASH_START, false);
    }

    //! Show the start or stop icon for FLASH_MS.
    private function flash(kind as Number, openMenuAfter as Boolean) as Void {
        flashKind = kind;
        flashUntil = System.getTimer() + FLASH_MS;
        if (kind == FLASH_START) {
            startRingUntil = System.getTimer() + START_RING_MS;
        }
        _menuAfterFlash = openMenuAfter;
        var timer = _flashTimer;
        if (timer == null) {
            timer = new Timer.Timer();
            _flashTimer = timer;
        } else {
            timer.stop();
        }
        timer.start(method(:onFlashEnd), FLASH_MS, false);
        WatchUi.requestUpdate();
    }

    function onFlashEnd() as Void {
        WatchUi.requestUpdate();
        if (_menuAfterFlash && state == STATE_PAUSED) {
            _menuAfterFlash = false;
            StopMenu.show();
        }
    }

    function lap() as Void {
        var session = _session;
        if (session == null || state != STATE_RECORDING) {
            return;
        }
        var now = timerMs();
        updateFitFields();
        session.addLap();
        laps.add(lapRecord(now - lapStartMs));

        lapAlertNumber = lapNumber;
        lapAlertTimeMs = now - lapStartMs;
        lapAlertTotalMs = now;
        lapAlertUntil = System.getTimer() + LAP_ALERT_MS;

        lapNumber += 1;
        lapStartMs = now;
        _lapRateSum = 0.0;
        _lapRateSecs = 0.0;
        _lapHrSum = 0.0;
        _lapHrSecs = 0.0;
        _lapMaxHr = null;
        _lapStartCalories = currentCalories();
        alert(Attention.TONE_LAP);
    }

    function save() as Void {
        var session = _session;
        if (session == null) {
            return;
        }
        updateFitFields();
        var info = Activity.getActivityInfo();
        var aerobic = null;
        var anaerobic = null;
        var calories = null;
        var elapsed = null;
        if (info != null) {
            if (info has :trainingEffect) {
                aerobic = info.trainingEffect;
            }
            if (info has :anaerobicTrainingEffect) {
                anaerobic = info.anaerobicTrainingEffect;
            }
            calories = info.calories;
            elapsed = info.elapsedTime;
        }
        laps.add(lapRecord(lapTimeMs()));
        summary = {
            :name => activitySessionName(activityType),
            :timeMs => timerMs(),
            :elapsedMs => elapsed,
            :avgRate => averageRespRate(),
            :minRate => minRespRate,
            :maxRate => maxRespRate,
            :avgHr => info != null ? info.averageHeartRate : null,
            :maxHr => info != null ? info.maxHeartRate : null,
            :calories => calories,
            :aerobicTe => aerobic,
            :anaerobicTe => anaerobic,
            :laps => lapNumber
        };
        if (session.isRecording()) {
            session.stop();
        }
        // The file is written when the user leaves the summary (Done, BACK
        // or exiting the app), so that Delete can still discard it.
        state = STATE_SAVED;
        alert(Attention.TONE_SUCCESS);
    }

    //! Write the finished activity (summary Done / BACK / app exit).
    function commitSave() as Void {
        var session = _session;
        if (session != null) {
            session.save();
        }
        _session = null;
    }

    //! Delete the finished activity from the summary menu.
    function deleteActivity() as Void {
        var session = _session;
        if (session != null) {
            session.discard();
        }
        _session = null;
    }

    function discard() as Void {
        var session = _session;
        if (session != null) {
            if (session.isRecording()) {
                session.stop();
            }
            session.discard();
        }
        _session = null;
        state = STATE_READY;
    }

    //! Called when the app exits. An activity in progress is saved rather
    //! than lost.
    function shutdown() as Void {
        var timer = _timer;
        if (timer != null) {
            timer.stop();
            _timer = null;
        }
        var flashTimer = _flashTimer;
        if (flashTimer != null) {
            flashTimer.stop();
            _flashTimer = null;
        }
        if (_session != null && state != STATE_READY) {
            if (state != STATE_SAVED) {
                save();
            }
            commitSave();
        }
        Sensor.enableSensorEvents(null);
    }

    // ------------------------------------------------------------------
    // FIT developer fields
    // ------------------------------------------------------------------

    private function createFields(session as ActivityRecording.Session) as Void {
        _rateField = session.createField("resp_rate", FIELD_RESP_RATE, FitContributor.DATA_TYPE_FLOAT,
            { :mesgType => FitContributor.MESG_TYPE_RECORD, :units => "brpm" });
        _avgField = session.createField("avg_resp_rate", FIELD_AVG_RESP_RATE, FitContributor.DATA_TYPE_FLOAT,
            { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "brpm" });
        _lapRateField = session.createField("lap_resp_rate", FIELD_LAP_RESP_RATE, FitContributor.DATA_TYPE_FLOAT,
            { :mesgType => FitContributor.MESG_TYPE_LAP, :units => "brpm" });
    }

    //! Keeps every developer field current, so whichever FIT message the
    //! firmware writes next (record, lap or session) carries fresh values.
    private function updateFitFields() as Void {
        var rate = respRate;
        var field = _rateField;
        if (field != null && rate != null) {
            field.setData(rate);
        }
        field = _avgField;
        var avg = averageRespRate();
        if (field != null && avg != null) {
            field.setData(avg);
        }
        field = _lapRateField;
        var lapAvg = lapAverageRespRate();
        if (field != null && lapAvg != null) {
            field.setData(lapAvg);
        }
    }

    // ------------------------------------------------------------------
    // Tones and vibration, honouring the watch's system settings
    // ------------------------------------------------------------------

    private function alert(tone as Attention.Tone) as Void {
        var settings = System.getDeviceSettings();
        if (Attention has :playTone && settings.tonesOn) {
            Attention.playTone(tone);
        }
        if (Attention has :vibrate && settings.vibrateOn) {
            Attention.vibrate([new Attention.VibeProfile(75, 400)] as Array<Attention.VibeProfile>);
        }
    }
}
