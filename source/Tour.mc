import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

//! Screenshot tour for CI (tools/ci_screens.py). Only compiled into test
//! builds: monkey.jungle excludes the (:tour) code, tools/tour.jungle
//! excludes the (:notour) stub instead. The tour shows every screen with
//! fixed sample values and prints "BFSHOT <name>" once each one has been
//! drawn; the CI script captures the simulator display at that moment.

(:notour)
function startTour() as Void {
}

(:tour)
function startTour() as Void {
    $.tourRunner = new TourRunner();
}

(:tour)
var tourRunner as TourRunner or Null = null;

// Two tours: the full one (every screen plus font measurement frames for
// fonts.csv, built with tools/tour_full.jungle, used for the Descent Mk2)
// and a shorter one for the other watches (tools/tour.jungle).
(:tour, :tourfull)
function tourSteps() as Array<String> {
    return [
        "calib-white", "calib-black",
        "font-0", "font-1", "font-2", "font-3", "font-4",
        "font-5", "font-6", "font-7", "font-8",
        "ready-battery", "ready-options", "data", "data-paused",
        "flash-start", "flash-stop", "lap",
        "data-black", "lap-black",
        "stop-menu", "discard",
        "summary-1", "summary-2", "summary-3", "summary-menu",
        "all-stats-1", "all-stats-2", "te-1", "te-2", "hr-zones",
        "laps", "lap-summary", "settings"
    ] as Array<String>;
}

(:tour, :tourquick)
function tourSteps() as Array<String> {
    return [
        "calib-white", "calib-black",
        "ready-options", "data", "data-paused", "lap", "data-black",
        "stop-menu", "summary-1", "summary-menu", "all-stats-1",
        "te-1", "hr-zones", "laps", "settings"
    ] as Array<String>;
}

(:tour)
class TourRunner {
    // Each step is shown on one tick and announced on the next, so the
    // simulator has half a second to draw it.
    const TICK_MS = 500;

    private var _timer as Timer.Timer;
    private var _tick as Number = 0;
    private var _names as Array<String> = $.tourSteps();
    private var _laps as LapsView or Null = null;
    private var _pushed as Boolean = false;
    private var _background as Number;  // set in initialize()

    function initialize() {
        _background = Theme.readBackground();
        var m = getModel();
        m.frozen = true;
        m.heartRate = 68;
        m.respRate = 6.0;
        m.stressScore = 14;
        m.fixedTimerMs = 754560;  // 12:34.56
        m.startMoment = Time.now();
        var sub = Layout.subscreen();
        if (sub != null) {
            System.println("BFSUB " + sub[0] + " " + sub[1] + " " + sub[2] + " " + sub[3]);
        }
        _timer = new Timer.Timer();
        _timer.start(method(:onTick), TICK_MS, true);
    }

    function onTick() as Void {
        var step = _tick / 2;
        if (step >= _names.size()) {
            _timer.stop();
            setBackground(_background);
            System.println("BFTOUR DONE");
            System.exit();
        }
        if (_tick % 2 == 0) {
            show(_names[step], step);
            WatchUi.requestUpdate();
        } else {
            var w = System.getDeviceSettings().screenWidth;
            var h = System.getDeviceSettings().screenHeight;
            System.println("BFSHOT " + _names[step] + " " + w + " " + h);
        }
        _tick += 1;
    }

    private function setBackground(choice as Number) as Void {
        Application.Properties.setValue("backgroundColor", choice);
        Theme.refresh();
    }

    private function switchTo(view as WatchUi.View, delegate as WatchUi.InputDelegate) as Void {
        if (_pushed) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            _pushed = false;
        }
        WatchUi.switchToView(view, delegate, WatchUi.SLIDE_IMMEDIATE);
    }

    private function show(name as String, step as Number) as Void {
        var m = getModel();
        var now = System.getTimer();
        var later = now + 60000;
        var none = new WatchUi.BehaviorDelegate();
        m.flashUntil = now;
        m.lapAlertUntil = now;
        m.startRingUntil = now;

        if (name.equals("calib-white") || name.equals("calib-black")) {
            switchTo(new CalibView(name.equals("calib-white")), none);
        } else if (name.find("font-") == 0) {
            // Font measurement frames: digits in one font, with the
            // metrics the watch reports for it
            var font = $.TOUR_FONTS[step - 2];  // full tour: steps 2-10
            System.println("BFFONT " + name + " " + Graphics.getFontHeight(font) + " "
                + Graphics.getFontAscent(font) + " " + Graphics.getFontDescent(font));
            switchTo(new FontView(font), none);
        } else if (name.equals("ready-battery") || name.equals("ready-options")) {
            m.state = STATE_READY;
            m.forceBanner = name.equals("ready-battery") ? 0 : 1;
            switchTo(new DataView(), none);
        } else if (name.equals("data") || name.equals("data-black")) {
            setBackground(name.equals("data") ? _background : BACKGROUND_BLACK);
            m.state = STATE_RECORDING;
            switchTo(new DataView(), none);
        } else if (name.equals("data-paused")) {
            m.state = STATE_PAUSED;
            switchTo(new DataView(), none);
        } else if (name.equals("flash-start") || name.equals("flash-stop")) {
            m.state = STATE_RECORDING;
            m.flashKind = name.equals("flash-start") ? FLASH_START : FLASH_STOP;
            m.flashUntil = later;
            switchTo(new DataView(), none);
        } else if (name.equals("lap") || name.equals("lap-black")) {
            setBackground(name.equals("lap") ? _background : BACKGROUND_BLACK);
            m.state = STATE_RECORDING;
            m.lapAlertUntil = later;
            m.lapAlertNumber = 3;
            m.lapAlertTimeMs = 75320;
            m.lapAlertTotalMs = 754560;
            switchTo(new DataView(), none);
        } else if (name.equals("stop-menu")) {
            setBackground(_background);
            m.state = STATE_PAUSED;
            switchTo(new MenuScreen(new StopMenuHeader(),
                [:resume, :save, :discard] as Array<Symbol>,
                [rezStr(Rez.Strings.MenuResume), rezStr(Rez.Strings.MenuSave), rezStr(Rez.Strings.MenuDiscard)] as Array<String>,
                true), none);
        } else if (name.equals("discard")) {
            switchTo(new MenuScreen(new DiscardHeader(rezStr(Rez.Strings.ConfirmDiscard)),
                [:no, :yes] as Array<Symbol>,
                [rezStr(Rez.Strings.MenuNo), rezStr(Rez.Strings.MenuYes)] as Array<String>,
                false), none);
        } else if (name.equals("summary-1") || name.equals("summary-2") || name.equals("summary-3")) {
            fillSummary(m);
            var view = new SummaryView();
            view.page = name.equals("summary-1") ? 0 : (name.equals("summary-2") ? 1 : 2);
            switchTo(view, none);
        } else if (name.equals("summary-menu")) {
            var page = new SummaryView();
            var menu = new SummaryMenuView(page);
            menu.move(2);
            switchTo(menu, none);
        } else if (name.equals("all-stats-1") || name.equals("all-stats-2")) {
            var view = new AllStatsView(allStatsTitle(), allStatsRows(m.summary as Dictionary));
            if (name.equals("all-stats-2")) {
                view.move(1);
            }
            switchTo(view, none);
        } else if (name.equals("te-1") || name.equals("te-2")) {
            var view = new TrainingEffectView();
            if (name.equals("te-2")) {
                view.move(1);
            }
            switchTo(view, none);
        } else if (name.equals("hr-zones")) {
            switchTo(new HeartRateZonesView(), none);
        } else if (name.equals("laps")) {
            var view = new LapsView();
            view.move(1);
            _laps = view;
            switchTo(view, none);
        } else if (name.equals("lap-summary")) {
            var laps = _laps;
            if (laps != null) {
                laps.openSelected();
                _pushed = true;
            }
        } else if (name.equals("settings")) {
            if (_pushed) {
                WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
                _pushed = false;
            }
            SettingsMenu.show();
            _pushed = true;
        }
    }

    private function fillSummary(m as ActivityModel) as Void {
        m.state = STATE_SAVED;
        m.minRespRate = 5.0;
        m.maxRespRate = 8.0;
        m.zoneSecs = [512.0, 240.0, 2.0, 0.0, 0.0] as Array<Float>;
        m.summary = {
            :name => "Breathwork",
            :timeMs => 754560,
            :elapsedMs => 760000,
            :avgRate => 6.2,
            :minRate => 5.0,
            :maxRate => 8.0,
            :avgHr => 64,
            :maxHr => 81,
            :calories => 37,
            :aerobicTe => 0.4,
            :anaerobicTe => 0.0,
            :laps => 8
        };
        var laps = [] as Array<Array>;
        for (var i = 1; i <= 8; i++) {
            laps.add([i, 60000 + i * 4310, 5.0 + i * 0.3, 60 + i, 70 + i, 4 + i % 3]);
        }
        m.laps = laps;
    }
}

//! Full-screen white or black, so the CI script can find the display area
//! in the simulator window (the pixels that differ between the two).
(:tour)
class CalibView extends WatchUi.View {
    private var _white as Boolean;

    function initialize(white as Boolean) {
        View.initialize();
        _white = white;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var c = _white ? Graphics.COLOR_WHITE : Graphics.COLOR_BLACK;
        dc.setColor(c, c);
        dc.clear();
    }
}

(:tour)
const TOUR_FONTS = [
    Graphics.FONT_XTINY, Graphics.FONT_TINY, Graphics.FONT_SMALL, Graphics.FONT_MEDIUM,
    Graphics.FONT_LARGE, Graphics.FONT_NUMBER_MILD, Graphics.FONT_NUMBER_MEDIUM,
    Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_THAI_HOT
] as Array<Graphics.FontDefinition>;

//! Digits "0123456789" in one font, white on black, centered with
//! TEXT_JUSTIFY_VCENTER, so the CI script can measure the real digit
//! height and position for each font on each watch.
(:tour)
class FontView extends WatchUi.View {
    private var _font as Graphics.FontDefinition;

    function initialize(font as Graphics.FontDefinition) {
        View.initialize();
        _font = font;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.drawText(dc.getWidth() / 2, dc.getHeight() / 2, _font, "0123456789",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
