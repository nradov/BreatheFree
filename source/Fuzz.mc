import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

//! Random-input ("monkey") testing for CI (tools/ci_fuzz.py). Only compiled
//! into fuzz builds: monkey.jungle and the tour jungles exclude the (:fuzz)
//! code, tools/fuzz.jungle excludes the (:nofuzz) stub instead.
//!
//! Every few hundred milliseconds it sends a random input to whatever view
//! is on top, through its delegate, in the order the system uses (the
//! behavior method first, the raw key / tap / swipe event if that returns
//! false). It prints each event ("BFEV"), the memory in use ("BFMEM") every
//! 20 events, and the seed, so a crash can be traced and repeated. When the
//! app exits (Done, Delete, Discard, BACK before start...) the CI script
//! starts it again with a new seed.

(:nofuzz)
function startFuzz() as Void {
}

(:fuzz)
function startFuzz() as Void {
    $.fuzzRunner = new FuzzRunner();
}

(:fuzz)
var fuzzRunner as FuzzRunner or Null = null;

(:fuzz)
class FuzzRunner {
    private var _timer as Timer.Timer;
    private var _count as Number = 0;
    private var _wait as Number = 0;
    private var _touch as Boolean;

    function initialize() {
        var seed = System.getTimer();
        Math.srand(seed);
        var settings = System.getDeviceSettings();
        _touch = settings.isTouchScreen;
        System.println("BFSEED " + seed);
        _timer = new Timer.Timer();
        _timer.start(method(:onTick), 100, true);
    }

    private function rand(n as Number) as Number {
        return (Math.rand() % n).abs();
    }

    function onTick() as Void {
        // Now and then wait a few seconds, so timers (flashes, the lap
        // banner, the stop menu coming back) get to fire in between.
        if (_wait > 0) {
            _wait -= 1;
            return;
        }
        if (rand(25) == 0) {
            _wait = 10 + rand(60);
        }
        _count += 1;
        var cur = WatchUi.getCurrentView();
        var view = cur[0];
        var delegate = cur[1];
        var name = event(view, delegate);
        System.println("BFEV " + _count + " " + name);
        if (_count % 20 == 0) {
            var stats = System.getSystemStats();
            System.println("BFMEM " + _count + " " + stats.usedMemory + " " + stats.totalMemory);
        }
    }

    //! One random input; returns its name for the log.
    private function event(view as WatchUi.View or Null, delegate as WatchUi.InputDelegates or Null) as String {
        if (delegate == null) {
            return "none";
        }
        if (delegate instanceof WatchUi.Menu2InputDelegate) {
            return menu2Event(view, delegate as WatchUi.Menu2InputDelegate);
        }
        var d = delegate as WatchUi.BehaviorDelegate;
        var r = rand(100);
        // Before the start BACK leaves the app; do that rarely, so runs
        // get deeper (recording, stop menu, summary, detail screens)
        if (r >= 25 && r < 40 && getModel().state == STATE_READY && rand(5) != 0) {
            r = 0;
        }
        if (r < 25) {
            // START: onSelect, then the key
            if (!d.onSelect()) {
                d.onKey(new WatchUi.KeyEvent(WatchUi.KEY_ENTER, WatchUi.PRESS_TYPE_ACTION));
            }
            return "start";
        } else if (r < 40) {
            // BACK / LAP: onBack, then the key; with neither handled the
            // system pops the view, which on the first view leaves the app
            var handled = d.onBack();
            if (!handled) {
                d.onKeyPressed(new WatchUi.KeyEvent(WatchUi.KEY_ESC, WatchUi.PRESS_TYPE_DOWN));
                handled = d.onKey(new WatchUi.KeyEvent(WatchUi.KEY_ESC, WatchUi.PRESS_TYPE_ACTION));
            }
            if (!handled) {
                WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            }
            return "back";
        } else if (r < 52) {
            if (!d.onPreviousPage()) {
                d.onKey(new WatchUi.KeyEvent(WatchUi.KEY_UP, WatchUi.PRESS_TYPE_ACTION));
            }
            return "up";
        } else if (r < 64) {
            if (!d.onNextPage()) {
                d.onKey(new WatchUi.KeyEvent(WatchUi.KEY_DOWN, WatchUi.PRESS_TYPE_ACTION));
            }
            return "down";
        } else if (r < 70) {
            if (!d.onMenu()) {
                d.onKey(new WatchUi.KeyEvent(WatchUi.KEY_MENU, WatchUi.PRESS_TYPE_ACTION));
            }
            return "menu";
        } else if (r < 74) {
            d.onKey(new WatchUi.KeyEvent(WatchUi.KEY_LAP, WatchUi.PRESS_TYPE_ACTION));
            return "lap-key";
        } else if (r < 88) {
            var s = System.getDeviceSettings();
            var x = rand(s.screenWidth);
            var y = rand(s.screenHeight);
            if (!d.onSelect()) {
                d.onTap(new WatchUi.ClickEvent(x, y, WatchUi.CLICK_TYPE_TAP));
            }
            return "tap " + x + "," + y;
        } else {
            var dirs = [WatchUi.SWIPE_UP, WatchUi.SWIPE_DOWN, WatchUi.SWIPE_LEFT, WatchUi.SWIPE_RIGHT];
            var dir = dirs[rand(4)] as WatchUi.SwipeDirection;
            // On touch screens a swipe right is the BACK behavior first
            var handled = false;
            if (_touch && dir == WatchUi.SWIPE_RIGHT) {
                handled = d.onBack();
            } else if (_touch && dir == WatchUi.SWIPE_UP) {
                handled = d.onNextPage();
            } else if (_touch && dir == WatchUi.SWIPE_DOWN) {
                handled = d.onPreviousPage();
            }
            if (!handled) {
                handled = d.onSwipe(new WatchUi.SwipeEvent(dir));
            }
            if (!handled && _touch && dir == WatchUi.SWIPE_RIGHT) {
                WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            }
            return "swipe " + dir;
        }
    }

    //! Settings menus (system Menu2): pick an item or go back.
    private function menu2Event(view as WatchUi.View or Null, d as WatchUi.Menu2InputDelegate) as String {
        if (rand(3) == 0 || !(view instanceof WatchUi.Menu2)) {
            d.onBack();
            return "menu-back";
        }
        var menu = view as WatchUi.Menu2;
        var index = rand(3);
        var item = menu.getItem(index);
        if (item == null) {
            item = menu.getItem(0);
        }
        if (item == null) {
            d.onBack();
            return "menu-back";
        }
        d.onSelect(item);
        return "menu-select " + index;
    }
}
