import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Post-activity summary: three pages, switched with UP/DOWN, like the
//! built-in summary. Measured from the built-in Cardio summary on a
//! 280 x 280 reference screen (black background, white text):
//!   page 1: orange activity icon (x 128-156, y 17-56), time "0:01.7" with
//!           digits on rows 76-128, "68 bpm" centered on row 156, "0 C" on
//!           row 191.5
//!   page 2: "TRAINING EFFECT" on row 69, aerobic / anaerobic values
//!           (rows 122-170) and labels (row 189) in columns centered at
//!           29% and 71% of the width
//!   page 3: the built-in Training Status page isn't available to apps, so
//!           BreatheFree shows Respiration in the same layout: title on
//!           row 76, average rate on row 117.5, Min / Max labels on row
//!           157.5 and values on row 194.5 in the same two columns
//!   page dots on the left (x 8; rows 120, 140, 160)
//!   START hint: white arc at the START button (radius 135, 20-40 degrees)
//!           with a green check mark
//! START opens the summary menu; BACK is Done.
class SummaryView extends WatchUi.View {
    const PAGES = 3;
    const ICON_COLOR = 0xFF4B00;
    const CHECK_COLOR = 0x72E458;

    var page as Number = 0;

    function initialize() {
        View.initialize();
    }

    function changePage(step as Number) as Void {
        page = ((page + step) % PAGES + PAGES) % PAGES;
        WatchUi.requestUpdate();
    }

    private function str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        drawPage(dc);
    }

    //! Also used as the background of the summary menu.
    function drawPage(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var s = getModel().summary;
        if (s == null) {
            return;
        }
        if (page == 0) {
            drawTimePage(dc, s);
        } else if (page == 1) {
            drawTrainingEffectPage(dc, s);
        } else {
            drawRespirationPage(dc, s);
        }
        drawPageDots(dc);
        drawStartHint(dc);
    }

    private function center(dc as Graphics.Dc, x as Number, y as Number, font as Graphics.FontType,
            text as String, color as Graphics.ColorType) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function bigValue(dc as Graphics.Dc, x as Number, top as Number, bottom as Number,
            maxW as Number, text as String) as Void {
        var font = DrawUtil.fitFont(dc, text, maxW, bottom - top);
        center(dc, x, (top + bottom) / 2, font, text, Graphics.COLOR_WHITE);
    }

    private function formatTe(value as Float or Null) as String {
        return value == null ? DrawUtil.EMPTY : value.format("%.1f");
    }

    // Page 1: activity icon, time, average heart rate, calories
    private function drawTimePage(dc as Graphics.Dc, s as Dictionary) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var top = Layout.scale(h, 76);
        var bottom = Layout.scale(h, 128);
        drawActivityIcon(dc, Layout.cx(w, 0, bottom, Layout.scale(w, 142)), Layout.scale(h, 36.5), Layout.scale(h, 40));
        bigValue(dc, Layout.cx(w, top, bottom, cx), top, bottom, Layout.room(w, top, bottom, Layout.scale(w, 210)),
            DrawUtil.formatDurationTenths(s[:timeMs] as Number));
        center(dc, cx, Layout.scale(h, 156), Graphics.FONT_SMALL,
            DrawUtil.formatNumber(s[:avgHr] as Number or Null) + " " + str(Rez.Strings.UnitBpm), Graphics.COLOR_WHITE);
        center(dc, cx, Layout.scale(h, 191.5), Graphics.FONT_SMALL,
            DrawUtil.formatNumber(s[:calories] as Number or Null) + " " + str(Rez.Strings.UnitCalories), Graphics.COLOR_WHITE);
    }

    // Page 2: training effect
    private function drawTrainingEffectPage(dc as Graphics.Dc, s as Dictionary) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var left = Layout.scale(w, 81);
        var right = Layout.scale(w, 199);
        var titleY = Layout.scale(h, 69);
        var title = str(Rez.Strings.TitleTrainingEffect);
        var top = titleY - Layout.scale(h, 10);
        var bottom = titleY + Layout.scale(h, 10);
        center(dc, Layout.cx(w, top, bottom, w / 2), titleY,
            DrawUtil.fitTextFont(dc, title, Layout.room(w, top, bottom, w), Graphics.FONT_TINY), title, Graphics.COLOR_WHITE);
        bigValue(dc, left, Layout.scale(h, 122), Layout.scale(h, 170), Layout.scale(w, 100), formatTe(s[:aerobicTe] as Float or Null));
        bigValue(dc, right, Layout.scale(h, 122), Layout.scale(h, 170), Layout.scale(w, 100), formatTe(s[:anaerobicTe] as Float or Null));
        center(dc, left, Layout.scale(h, 189), Graphics.FONT_SMALL, str(Rez.Strings.LabelAerobic), Graphics.COLOR_WHITE);
        center(dc, right, Layout.scale(h, 189), Graphics.FONT_SMALL, str(Rez.Strings.LabelAnaerobic), Graphics.COLOR_WHITE);
    }

    // Page 3: respiration, in the layout of the built-in Training Status page
    private function drawRespirationPage(dc as Graphics.Dc, s as Dictionary) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var left = Layout.scale(w, 78);
        var right = Layout.scale(w, 200);
        var titleY = Layout.scale(h, 76);
        center(dc, Layout.cx(w, titleY - Layout.scale(h, 12), titleY + Layout.scale(h, 12), w / 2), titleY,
            Graphics.FONT_SMALL, str(Rez.Strings.TitleRespiration), Graphics.COLOR_WHITE);
        center(dc, w / 2, Layout.scale(h, 117.5), Graphics.FONT_LARGE,
            DrawUtil.formatRate(s[:avgRate] as Float or Null) + " " + str(Rez.Strings.UnitBrpm), Graphics.COLOR_WHITE);
        center(dc, left, Layout.scale(h, 157.5), Graphics.FONT_SMALL, str(Rez.Strings.LabelMin), Graphics.COLOR_WHITE);
        center(dc, right, Layout.scale(h, 157.5), Graphics.FONT_SMALL, str(Rez.Strings.LabelMax), Graphics.COLOR_WHITE);
        center(dc, left, Layout.scale(h, 194.5), Graphics.FONT_MEDIUM,
            DrawUtil.formatRateWhole(s[:minRate] as Float or Null), Graphics.COLOR_WHITE);
        center(dc, right, Layout.scale(h, 194.5), Graphics.FONT_MEDIUM,
            DrawUtil.formatRateWhole(s[:maxRate] as Float or Null), Graphics.COLOR_WHITE);
    }

    //! Orange lungs icon in place of the built-in activity icon.
    private function drawActivityIcon(dc as Graphics.Dc, cx as Number, cy as Number, size as Number) as Void {
        dc.setColor(Theme.ink(ICON_COLOR, Graphics.COLOR_WHITE), Graphics.COLOR_TRANSPARENT);
        var lobeW = size * 3 / 16;
        var lobeH = size * 7 / 20;
        var gap = size / 10;
        // Windpipe
        dc.fillRectangle(cx - size / 20, cy - size / 2, size / 10, size / 2);
        // Lungs
        dc.fillEllipse(cx - gap - lobeW, cy + size / 8, lobeW, lobeH);
        dc.fillEllipse(cx + gap + lobeW, cy + size / 8, lobeW, lobeH);
    }

    private function drawPageDots(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var x = Layout.scale(w, 8);
        var r = Layout.scale(w, 3.5);
        for (var i = 0; i < PAGES; i++) {
            var y = Layout.scale(h, 120 + 20 * i);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            if (i == page) {
                dc.fillCircle(x, y, r);
            } else {
                dc.drawCircle(x, y, r);
            }
        }
    }

    //! White arc next to the START button with a green check mark. On the
    //! Instinct the check goes in the subscreen, next to START.
    private function drawStartHint(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var pen = Layout.scale(w, 4);
        if (pen < 2) {
            pen = 2;
        }
        dc.setPenWidth(pen);
        var check = Theme.ink(CHECK_COLOR, Graphics.COLOR_WHITE);
        var sub = Layout.subscreen();
        if (sub != null) {
            var u = sub[2] / 10;
            var x = sub[0] + sub[2] / 2;
            var y = sub[1] + sub[3] / 2;
            dc.setColor(check, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(x - 3 * u, y, x - u, y + 2 * u);
            dc.drawLine(x - u, y + 2 * u, x + 3 * u, y - 2 * u);
            dc.setPenWidth(1);
            return;
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (DrawUtil.isRound()) {
            dc.drawArc(w / 2, h / 2, Layout.scale(w, 135), Graphics.ARC_COUNTER_CLOCKWISE, 20, 40);
        }
        dc.setColor(check, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(Layout.scale(w, 229), Layout.scale(h, 81), Layout.scale(w, 234), Layout.scale(h, 87));
        dc.drawLine(Layout.scale(w, 234), Layout.scale(h, 87), Layout.scale(w, 246), Layout.scale(h, 75));
        dc.setPenWidth(1);
    }
}

//! UP/DOWN switch pages, START opens the summary menu, BACK is Done.
class SummaryDelegate extends WatchUi.BehaviorDelegate {
    private var _view as SummaryView;

    function initialize(view as SummaryView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean {
        _view.changePage(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.changePage(-1);
        return true;
    }

    // On some watches (Venu Sq 2) the START button doesn't arrive as
    // onSelect, so START is handled in onKey, like the other screens, and a
    // tap opens the menu on touch screens.
    function onSelect() as Boolean {
        return false;
    }

    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        if (keyEvent.getKey() == WatchUi.KEY_ENTER) {
            openMenu();
            return true;
        }
        return false;
    }

    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        openMenu();
        return true;
    }

    private function openMenu() as Void {
        var menu = new SummaryMenuView(_view);
        WatchUi.pushView(menu, new SummaryMenuDelegate(menu), WatchUi.SLIDE_LEFT);
    }

    function onBack() as Boolean {
        finishSummary();
        return true;
    }
}

//! Done: write the activity and leave the app.
function finishSummary() as Void {
    getModel().commitSave();
    System.exit();
}

//! Summary menu, sliding in from the right over the summary page. Measured
//! from the built-in menu: white panel from x 64 to the right edge, the
//! summary page still visible to the left; selected item in large black
//! text centered on row 139 with a 4 px black bar at x 67-70; other items
//! in smaller dark grey (#555555) text, 47.5 px apart; text starts at x 76.
//! The list doesn't wrap visually (nothing below the last item).
class SummaryMenuView extends WatchUi.View {
    private var _summary as SummaryView;
    private var _ids as Array<Symbol>;
    private var _labels as Array<String>;
    private var _focus as Number = 0;

    function initialize(summary as SummaryView) {
        View.initialize();
        _summary = summary;
        _ids = [:done, :allStats, :trainingEffect, :heartRate, :laps, :delete] as Array<Symbol>;
        _labels = [
            str(Rez.Strings.MenuDone), str(Rez.Strings.MenuAllStats), str(Rez.Strings.MenuTrainingEffect),
            str(Rez.Strings.MenuHeartRate), str(Rez.Strings.MenuLaps), str(Rez.Strings.MenuDelete)
        ] as Array<String>;
    }

    private function str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    function move(step as Number) as Void {
        var n = _ids.size();
        _focus = ((_focus + step) % n + n) % n;
        WatchUi.requestUpdate();
    }

    function focusedId() as Symbol {
        return _ids[_focus];
    }

    //! For touch screens: the item index at screen row y, or -1.
    function itemAt(y as Number) as Number {
        var h = System.getDeviceSettings().screenHeight;
        var step = Layout.scale(h, 47.5);
        var offset = y - Layout.scale(h, 139);
        var k = (offset + (offset >= 0 ? step / 2 : -step / 2)) / step;
        var index = _focus + k;
        return (index >= 0 && index < _ids.size()) ? index : -1;
    }

    function setFocus(index as Number) as Void {
        _focus = index;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        _summary.drawPage(dc);

        var panelX = Layout.scale(w, 64);
        dc.setColor(Theme.uiPanel(), Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(panelX, 0, w - panelX, h);

        var cy = Layout.scale(h, 139);
        var step = Layout.scale(h, 47.5);
        var textX = Layout.scale(w, 76);

        // Selection bar
        dc.setColor(Theme.uiText(), Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(Layout.scale(w, 67), cy - Layout.scale(h, 20), Layout.scale(w, 4), Layout.scale(h, 40));

        for (var i = 0; i < _ids.size(); i++) {
            var y = cy + (i - _focus) * step;
            if (y < -step || y > h + step) {
                continue;
            }
            var focused = i == _focus;
            dc.setColor(focused ? Theme.uiText() : Theme.uiSubtle(), Graphics.COLOR_TRANSPARENT);
            // Fit between the text start and the screen edge at this row
            var rightEdge = w / 2 + DrawUtil.widthAt(dc, y) / 2;
            var free = Layout.span(w, y - step / 2, y + step / 2)[1];
            if (free < rightEdge) {
                rightEdge = free;
            }
            var font = DrawUtil.fitTextFont(dc, _labels[i], rightEdge - textX - Layout.scale(w, 8),
                focused ? Graphics.FONT_LARGE : Graphics.FONT_SMALL);
            dc.drawText(textX, y, font, _labels[i],
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }
}

class SummaryMenuDelegate extends WatchUi.BehaviorDelegate {
    private var _menu as SummaryMenuView;

    function initialize(menu as SummaryMenuView) {
        BehaviorDelegate.initialize();
        _menu = menu;
    }

    function onNextPage() as Boolean {
        _menu.move(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        _menu.move(-1);
        return true;
    }

    // START arrives as onSelect first; returning false passes it on to
    // onKey, so taps (also onSelect) can be handled by position in onTap.
    function onSelect() as Boolean {
        return false;
    }

    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        if (keyEvent.getKey() == WatchUi.KEY_ENTER) {
            activate();
            return true;
        }
        return false;
    }

    //! Touch screens: tap an item to select it.
    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        var index = _menu.itemAt(clickEvent.getCoordinates()[1]);
        if (index >= 0) {
            _menu.setFocus(index);
            activate();
        }
        return true;
    }

    private function activate() as Boolean {
        var id = _menu.focusedId();
        if (id == :done) {
            finishSummary();
        } else if (id == :allStats) {
            var view = new AllStatsView(allStatsTitle(), $.allStatsRows(getModel().summary as Dictionary));
            WatchUi.pushView(view, new DetailDelegate(view), WatchUi.SLIDE_LEFT);
        } else if (id == :trainingEffect) {
            var view = new TrainingEffectView();
            WatchUi.pushView(view, new DetailDelegate(view), WatchUi.SLIDE_LEFT);
        } else if (id == :heartRate) {
            var view = new HeartRateZonesView();
            WatchUi.pushView(view, new DetailDelegate(view), WatchUi.SLIDE_LEFT);
        } else if (id == :laps) {
            var view = new LapsView();
            WatchUi.pushView(view, new DetailDelegate(view), WatchUi.SLIDE_LEFT);
        } else if (id == :delete) {
            StopMenu.confirmDelete();
        }
        return true;
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}

//! All Stats rows, "Label:" / value, like the built-in list, with
//! respiration added and no speed.
function allStatsRows(s as Dictionary) as Array<Array<String>> {
    var bpm = " " + rezStr(Rez.Strings.UnitBpm);
    var brpm = " " + rezStr(Rez.Strings.UnitBrpm);
    return [
        [rezStr(Rez.Strings.StatTime), SummaryStyle.formatHundredths(s[:timeMs] as Number)],
        [rezStr(Rez.Strings.StatCalories), DrawUtil.formatNumber(s[:calories] as Number or Null) + " " + rezStr(Rez.Strings.UnitCalories)],
        [rezStr(Rez.Strings.StatAvgHr), DrawUtil.formatNumber(s[:avgHr] as Number or Null) + bpm],
        [rezStr(Rez.Strings.StatMaxHr), DrawUtil.formatNumber(s[:maxHr] as Number or Null) + bpm],
        [rezStr(Rez.Strings.StatAvgResp), DrawUtil.formatRate(s[:avgRate] as Float or Null) + brpm],
        [rezStr(Rez.Strings.StatMinResp), DrawUtil.formatRateWhole(s[:minRate] as Float or Null) + brpm],
        [rezStr(Rez.Strings.StatMaxResp), DrawUtil.formatRateWhole(s[:maxRate] as Float or Null) + brpm],
        [rezStr(Rez.Strings.StatAerobic), SummaryStyle.formatTe(s[:aerobicTe] as Float or Null)],
        [rezStr(Rez.Strings.StatAnaerobic), SummaryStyle.formatTe(s[:anaerobicTe] as Float or Null)]
    ] as Array<Array<String>>;
}

function rezStr(id as ResourceId) as String {
    return WatchUi.loadResource(id) as String;
}
