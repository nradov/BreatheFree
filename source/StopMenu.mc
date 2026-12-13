import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! The stop menu and the Discard? prompt, drawn by the app itself so they
//! can match the built-in screens exactly. (The system menu control scrolls
//! its header away once you move past the first item, and on Connect IQ 3.x
//! it doesn't let apps set the header height.)
//!
//! Measured from the built-in Cardio profile on a 280 x 280 Descent Mk2:
//!   rows 0-139     black header
//!   rows 140-197   selected item, large text centered on row 168.5
//!   rows 198-199   full-width black divider
//!   rows 200-      next item, smaller text centered on row 218.5; nothing
//!                  else below it (after the last item the area is blank)
//!   rows 260-267   down arrow, 16 px wide (x 132-147), always shown
//!   6 px #F80000 ring around the display (stop menu only)
//! Up/Down move the selection; START selects; BACK goes back.
class MenuScreen extends WatchUi.View {
    private var _ids as Array<Symbol>;
    private var _labels as Array<String>;
    private var _header as StopMenuHeader or DiscardHeader;
    private var _ring as Boolean;
    private var _focus as Number = 0;

    function initialize(header as StopMenuHeader or DiscardHeader, ids as Array<Symbol>,
            labels as Array<String>, ring as Boolean) {
        View.initialize();
        _header = header;
        _ids = ids;
        _labels = labels;
        _ring = ring;
    }

    function move(step as Number) as Void {
        var n = _ids.size();
        _focus = ((_focus + step) % n + n) % n;
        WatchUi.requestUpdate();
    }

    function focusedId() as Symbol {
        return _ids[_focus];
    }

    //! Scale a row or column measured on the 280 px built-in screen.
    private function px(size as Number, value as Float or Number) as Number {
        return (size * value / 280.0 + 0.5).toNumber();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var justify = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_WHITE);
        dc.clear();

        // Header
        var headerH = px(h, 140);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.fillRectangle(0, 0, w, headerH);
        _header.draw(dc, headerH);

        // Selected item and the divider under it
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, px(h, 168.5), Graphics.FONT_LARGE, _labels[_focus], justify);
        dc.fillRectangle(0, px(h, 198), w, px(h, 2));

        // Next item (none after the last one)
        if (_focus < _ids.size() - 1) {
            dc.drawText(cx, px(h, 218.5), Graphics.FONT_SMALL, _labels[_focus + 1], justify);
        }

        // Down arrow, always shown
        var top = px(h, 260);
        var half = px(w, 8);
        dc.fillPolygon([[cx - half, top], [cx + half, top], [cx, top + px(h, 8)]]);

        if (_ring) {
            DrawUtil.drawStopRing(dc);
        }
    }
}

class MenuScreenDelegate extends WatchUi.BehaviorDelegate {
    private var _view as MenuScreen;
    private var _handler as PauseMenuHandler or DiscardMenuHandler or DeleteMenuHandler;

    function initialize(view as MenuScreen, handler as PauseMenuHandler or DiscardMenuHandler or DeleteMenuHandler) {
        BehaviorDelegate.initialize();
        _view = view;
        _handler = handler;
    }

    function onNextPage() as Boolean {
        _view.move(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.move(-1);
        return true;
    }

    //! START (or a tap) selects the highlighted item.
    function onSelect() as Boolean {
        _handler.select(_view.focusedId());
        return true;
    }

    function onBack() as Boolean {
        _handler.back();
        return true;
    }

    function onMenu() as Boolean {
        return true;
    }
}

//! Stop menu header: one metric at a time, rotating every 3 seconds. On
//! the built-in screen (140 px header): label capitals on rows 46-57,
//! value digits on rows 73-125; the timer's hundredths are a superscript
//! about half as tall, top-aligned with the digits.
class StopMenuHeader {
    const ROTATE_MS = 3000;

    private var _labels as Array<String>;

    function initialize() {
        _labels = [
            WatchUi.loadResource(Rez.Strings.LabelTime) as String,
            WatchUi.loadResource(Rez.Strings.LabelHeartRate) as String,
            WatchUi.loadResource(Rez.Strings.LabelAvgResp) as String,
            WatchUi.loadResource(Rez.Strings.LabelCalories) as String
        ];
    }

    function draw(dc as Graphics.Dc, th as Number) as Void {
        var w = dc.getWidth();
        var cx = w / 2;
        var index = DrawUtil.phase(ROTATE_MS, _labels.size());
        var m = getModel();

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (th * 51.5 / 140.0).toNumber(), Graphics.FONT_XTINY, _labels[index],
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var band = [(th * 73 / 140.0).toNumber(), (th * 125 / 140.0).toNumber()];
        var maxW = (w * 0.68).toNumber();
        if (index == 0) {
            DrawUtil.drawTimerValue(dc, m.timerMs(), true, cx, band, maxW, Graphics.COLOR_WHITE);
            return;
        }
        var text;
        if (index == 1) {
            text = m.hasHeartRate() ? DrawUtil.formatNumber(m.heartRate) : DrawUtil.EMPTY;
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

//! Discard? header: the question centered on row 87 (of a 140 px header).
class DiscardHeader {
    private var _text as String;

    //! A question such as "Discard?" or "Delete?".
    function initialize(text as String) {
        _text = text;
    }

    function draw(dc as Graphics.Dc, th as Number) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, (th * 87 / 140.0).toNumber(), Graphics.FONT_MEDIUM, _text,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

module StopMenu {
    function show() as Void {
        $.getModel().stopMenuOpen = true;
        var view = new $.MenuScreen(new $.StopMenuHeader(),
            [:resume, :save, :discard] as Array<Symbol>,
            [str(Rez.Strings.MenuResume), str(Rez.Strings.MenuSave), str(Rez.Strings.MenuDiscard)] as Array<String>,
            true);
        WatchUi.pushView(view, new $.MenuScreenDelegate(view, new $.PauseMenuHandler()), WatchUi.SLIDE_UP);
    }

    //! Discard? with No selected first, as on the built-in prompt.
    function confirmDiscard() as Void {
        var view = new $.MenuScreen(new $.DiscardHeader(str(Rez.Strings.ConfirmDiscard)),
            [:no, :yes] as Array<Symbol>,
            [str(Rez.Strings.MenuNo), str(Rez.Strings.MenuYes)] as Array<String>,
            false);
        WatchUi.pushView(view, new $.MenuScreenDelegate(view, new $.DiscardMenuHandler()), WatchUi.SLIDE_UP);
    }

    //! Delete? (from the summary menu) with No selected first.
    function confirmDelete() as Void {
        var view = new $.MenuScreen(new $.DiscardHeader(str(Rez.Strings.ConfirmDelete)),
            [:no, :yes] as Array<Symbol>,
            [str(Rez.Strings.MenuNo), str(Rez.Strings.MenuYes)] as Array<String>,
            false);
        WatchUi.pushView(view, new $.MenuScreenDelegate(view, new $.DeleteMenuHandler()), WatchUi.SLIDE_UP);
    }

    function str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }
}
