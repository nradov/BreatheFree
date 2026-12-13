import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Button handling for the activity screens, mirroring the built-in
//! activity profiles:
//!   START/STOP  start the timer / stop it and open the Resume-Save-Discard menu
//!   BACK/LAP    record a lap while the timer runs (exit before start)
//!   UP or hold MENU  settings (before start)
class DataDelegate extends WatchUi.BehaviorDelegate {
    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        var key = keyEvent.getKey();
        var m = getModel();
        m.noteInput();

        if (key == WatchUi.KEY_ENTER) {
            startStop(m);
            return true;
        }

        if (key == WatchUi.KEY_ESC || key == WatchUi.KEY_LAP) {
            if (m.state == STATE_RECORDING) {
                m.lap();
                WatchUi.requestUpdate();
                return true;
            }
            if (m.state == STATE_PAUSED) {
                showPauseMenu();
                return true;
            }
            // Before start, BACK leaves the app.
            return false;
        }
        return false;
    }

    private function startStop(m as ActivityModel) as Void {
        if (m.state == STATE_READY) {
            m.start();
        } else if (m.state == STATE_RECORDING) {
            // Flashes the red square, then opens the stop menu.
            m.pause();
        } else if (m.state == STATE_PAUSED) {
            m.resume();
        }
        WatchUi.requestUpdate();
    }

    private function showPauseMenu() as Void {
        StopMenu.show();
    }

    // A BehaviorDelegate calls the behavior method (onSelect, onBack) first
    // and only passes the raw event on to onKey / onTap / onSwipe when the
    // behavior returns false. START and BACK/LAP are handled in onKey, so
    // these must return false for button presses to let the key events
    // through.

    function onSelect() as Boolean {
        return false;
    }

    //! On touch watches a swipe right is also delivered as BACK, and if
    //! onBack returns false the system pops the view and the app exits
    //! (the simulator then shows the Connect IQ triangle). A physical BACK
    //! press is preceded by onKeyPressed(KEY_ESC); anything else is a swipe.
    private var _escPressedAt as Number or Null = null;

    function onKeyPressed(keyEvent as WatchUi.KeyEvent) as Boolean {
        if (keyEvent.getKey() == WatchUi.KEY_ESC) {
            _escPressedAt = System.getTimer();
        }
        return false;
    }

    function onBack() as Boolean {
        var t = _escPressedAt;
        _escPressedAt = null;
        if (t != null && System.getTimer() - t < 2000) {
            // Real BACK button: let onKey handle it (lap, menu or exit).
            return false;
        }
        // Swipe right
        var m = getModel();
        m.noteInput();
        if (m.state == STATE_READY) {
            if (!Theme.hasUpButton()) {
                SettingsMenu.show();  // built-in: swipe for activity settings
                return true;
            }
            return false;  // leave the app, as before
        }
        return true;  // never abandon a running or stopped activity by swipe
    }

    //! Screen taps do nothing (the built-in apps also need a button press
    //! to start, stop or lap).
    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        getModel().noteInput();
        return true;
    }

    //! Swipe right on touch screens. Ignored during an activity so it can't
    //! be abandoned by accident; before start it leaves the app.
    function onSwipe(swipeEvent as WatchUi.SwipeEvent) as Boolean {
        getModel().noteInput();
        if (swipeEvent.getDirection() == WatchUi.SWIPE_RIGHT) {
            // Before start on touch watches without an UP button, swipe
            // right opens Options (the BACK button still leaves the app).
            if (getModel().state == STATE_READY && !Theme.hasUpButton()) {
                SettingsMenu.show();
                return true;
            }
            return getModel().state != STATE_READY;
        }
        return false;
    }

    function onMenu() as Boolean {
        getModel().noteInput();
        if (getModel().state == STATE_READY) {
            SettingsMenu.show();
        }
        return true;
    }

    //! UP before start opens the settings, like "Options" on the built-in
    //! profiles. During an activity UP and DOWN do nothing.
    function onPreviousPage() as Boolean {
        getModel().noteInput();
        if (getModel().state == STATE_READY) {
            SettingsMenu.show();
        }
        return true;
    }

    function onNextPage() as Boolean {
        getModel().noteInput();
        return true;
    }
}

//! Resume / Save / Discard, shown when the timer is stopped.
class PauseMenuHandler {
    function initialize() {
    }

    function select(id as Symbol) as Void {
        var m = getModel();
        if (id == :resume) {
            m.stopMenuOpen = false;
            m.resume();
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        } else if (id == :save) {
            m.save();
            var summary = new SummaryView();
            WatchUi.switchToView(summary, new SummaryDelegate(summary), WatchUi.SLIDE_UP);
        } else if (id == :discard) {
            StopMenu.confirmDiscard();
        }
    }

    //! Back returns to the stopped data screen (red ring); START there
    //! resumes. After 10 s without input the menu comes back.
    function back() as Void {
        var m = getModel();
        m.stopMenuOpen = false;
        m.noteInput();
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

//! Discard? prompt: No goes back to the stop menu, Yes discards and exits.
class DiscardMenuHandler {
    function initialize() {
    }

    function select(id as Symbol) as Void {
        if (id == :yes) {
            getModel().discard();
            System.exit();
        }
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }

    function back() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

//! Delete? prompt from the summary menu: Yes discards the activity and
//! exits; No goes back to the menu.
class DeleteMenuHandler {
    function initialize() {
    }

    function select(id as Symbol) as Void {
        if (id == :yes) {
            getModel().deleteActivity();
            System.exit();
        }
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }

    function back() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
