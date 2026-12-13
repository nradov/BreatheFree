import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Menus styled like the built-in activity stop screens. Measured from the
//! Cardio profile on a 280 x 280 Descent Mk2 screen:
//!   - black header across the top half, white list below
//!   - focused item 20.7% of the height, large bold text, centered at 60%
//!   - black divider under each item, inset to 14%-86% of the width
//!   - next item in smaller text
//!   - small down arrow (5.7% wide) at 93% of the height while more items
//!     follow
//!   - the stop menu (not the Discard? prompt) has a 6 px red ring
//!     (#F80000) around the display

// Index of the focused menu item, recorded by that item while it draws, so
// the menu foreground knows whether to show the down arrow.
var gMenuFocusIndex as Number = 0;

class ActivityMenu extends WatchUi.CustomMenu {
    private var _ring as Boolean;
    private var _count as Number = 0;

    function initialize(title as WatchUi.Drawable, ring as Boolean) {
        var h = System.getDeviceSettings().screenHeight;
        CustomMenu.initialize((h * 0.18).toNumber(), Graphics.COLOR_WHITE, {
            :title => title,
            :focusItemHeight => (h * 0.207).toNumber(),
            :titleItemHeight => h / 2,  // CIQ 4.0+; older devices use their default
            :theme => null              // CIQ 4.1.8+: use the white background
        });
        _ring = ring;
        $.gMenuFocusIndex = 0;
    }

    function addItem(item as WatchUi.CustomMenuItem) as Void {
        CustomMenu.addItem(item);
        _count += 1;
    }

    function drawForeground(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        if ($.gMenuFocusIndex < _count - 1) {
            var top = (h * 0.929).toNumber();
            var half = (w * 0.0285).toNumber();
            var tall = (h * 0.029).toNumber();
            if (half < 3) {
                half = 3;
            }
            if (tall < 2) {
                tall = 2;
            }
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[cx - half, top], [cx + half, top], [cx, top + tall]]);
        }

        if (_ring) {
            var pen = (w * 0.021).toNumber();
            if (pen < 3) {
                pen = 3;
            }
            dc.setColor(0xF80000, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(pen);
            if (DrawUtil.isRound()) {
                dc.drawCircle(cx, h / 2, cx - pen / 2);
            } else {
                dc.drawRectangle(pen / 2, pen / 2, w - pen, h - pen);
            }
            dc.setPenWidth(1);
        }
    }
}

//! One text entry: large text when focused, smaller otherwise, with a
//! divider underneath.
class ActivityMenuItem extends WatchUi.CustomMenuItem {
    private var _label as String;
    private var _index as Number;
    private var _last as Boolean;

    function initialize(id as Object, label as String, index as Number, last as Boolean) {
        CustomMenuItem.initialize(id, {});
        _label = label;
        _index = index;
        _last = last;
    }

    function draw(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var ih = dc.getHeight();
        var focused = isFocused();
        if (focused) {
            $.gMenuFocusIndex = _index;
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_WHITE);
        dc.fillRectangle(0, 0, w, ih);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, ih / 2, focused ? Graphics.FONT_LARGE : Graphics.FONT_MEDIUM, _label,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        if (!_last) {
            dc.setPenWidth(2);
            dc.drawLine((w * 0.14).toNumber(), ih - 1, (w * 0.86).toNumber(), ih - 1);
            dc.setPenWidth(1);
        }
    }
}

//! Header of the stop menu: one metric at a time - small label, large
//! value - rotating every 3 seconds. Positions are fractions of the header
//! height (half the screen on the built-in screen): label at 37%, value
//! centered at 71%.
class StopMenuTitle extends WatchUi.Drawable {
    const ROTATE_MS = 3000;

    private var _labels as Array<String>;

    function initialize() {
        Drawable.initialize({});
        _labels = [
            WatchUi.loadResource(Rez.Strings.LabelTime) as String,
            WatchUi.loadResource(Rez.Strings.LabelHeartRate) as String,
            WatchUi.loadResource(Rez.Strings.LabelAvgResp) as String,
            WatchUi.loadResource(Rez.Strings.LabelCalories) as String
        ];
    }

    function draw(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var th = dc.getHeight();
        var cx = w / 2;
        var index = DrawUtil.phase(ROTATE_MS, _labels.size());
        var m = getModel();

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.fillRectangle(0, 0, w, th);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (th * 0.372).toNumber(), Graphics.FONT_XTINY, _labels[index],
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var band = [(th * 0.5).toNumber(), (th * 0.92).toNumber()];
        var maxW = (w * 0.62).toNumber();
        if (index == 0) {
            // "0:06" with the hundredths as a superscript, as on the
            // built-in stop screen (the timer is stopped here).
            DrawUtil.drawTimerValue(dc, m.timerMs(), true, cx, band, maxW, Graphics.COLOR_WHITE);
            return;
        }
        var text;
        if (index == 1) {
            text = m.hasHeartRate() ? DrawUtil.formatNumber(m.heartRate) : "--";
        } else if (index == 2) {
            text = DrawUtil.formatRate(m.averageRespRate());
        } else {
            var info = Activity.getActivityInfo();
            text = DrawUtil.formatNumber(info != null ? info.calories : null);
        }
        var font = DrawUtil.fitFont(dc, text, maxW, band[1] - band[0]);
        dc.drawText(cx, (band[0] + band[1]) / 2, font, text,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

//! Header of the Discard? prompt: the question, centered at 62% of the
//! header height.
class DiscardTitle extends WatchUi.Drawable {
    function initialize() {
        Drawable.initialize({});
    }

    function draw(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var th = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.fillRectangle(0, 0, w, th);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, (th * 0.62).toNumber(), Graphics.FONT_MEDIUM,
            WatchUi.loadResource(Rez.Strings.ConfirmDiscard) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

module StopMenu {
    function show() as Void {
        var menu = new $.ActivityMenu(new $.StopMenuTitle(), true);
        menu.addItem(new $.ActivityMenuItem(:resume, WatchUi.loadResource(Rez.Strings.MenuResume) as String, 0, false));
        menu.addItem(new $.ActivityMenuItem(:save, WatchUi.loadResource(Rez.Strings.MenuSave) as String, 1, false));
        menu.addItem(new $.ActivityMenuItem(:discard, WatchUi.loadResource(Rez.Strings.MenuDiscard) as String, 2, true));
        WatchUi.pushView(menu, new $.PauseMenuDelegate(), WatchUi.SLIDE_UP);
    }

    //! Discard? with No focused first, as on the built-in prompt.
    function confirmDiscard() as Void {
        var menu = new $.ActivityMenu(new $.DiscardTitle(), false);
        menu.addItem(new $.ActivityMenuItem(:no, WatchUi.loadResource(Rez.Strings.MenuNo) as String, 0, false));
        menu.addItem(new $.ActivityMenuItem(:yes, WatchUi.loadResource(Rez.Strings.MenuYes) as String, 1, true));
        WatchUi.pushView(menu, new $.DiscardMenuDelegate(), WatchUi.SLIDE_UP);
    }
}
