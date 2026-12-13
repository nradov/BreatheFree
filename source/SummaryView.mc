import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Scale a position measured on the 280 x 280 built-in screens.
function sx(size as Number, value as Float or Number) as Number {
    return (size * value / 280.0 + 0.5).toNumber();
}

//! Post-activity summary: three pages, switched with UP/DOWN, like the
//! built-in summary. Measured from the built-in Cardio summary on a
//! 280 x 280 Descent Mk2 (black background, white text):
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
        drawActivityIcon(dc, sx(w, 142), sx(h, 36.5), sx(h, 40));
        bigValue(dc, cx, sx(h, 76), sx(h, 128), sx(w, 210),
            DrawUtil.formatDurationTenths(s[:timeMs] as Number));
        center(dc, cx, sx(h, 156), Graphics.FONT_SMALL,
            DrawUtil.formatNumber(s[:avgHr] as Number or Null) + " " + str(Rez.Strings.UnitBpm), Graphics.COLOR_WHITE);
        center(dc, cx, sx(h, 191.5), Graphics.FONT_SMALL,
            DrawUtil.formatNumber(s[:calories] as Number or Null) + " " + str(Rez.Strings.UnitCalories), Graphics.COLOR_WHITE);
    }

    // Page 2: training effect
    private function drawTrainingEffectPage(dc as Graphics.Dc, s as Dictionary) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var left = sx(w, 81);
        var right = sx(w, 199);
        center(dc, w / 2, sx(h, 69), Graphics.FONT_TINY, str(Rez.Strings.TitleTrainingEffect), Graphics.COLOR_WHITE);
        bigValue(dc, left, sx(h, 122), sx(h, 170), sx(w, 100), formatTe(s[:aerobicTe] as Float or Null));
        bigValue(dc, right, sx(h, 122), sx(h, 170), sx(w, 100), formatTe(s[:anaerobicTe] as Float or Null));
        center(dc, left, sx(h, 189), Graphics.FONT_SMALL, str(Rez.Strings.LabelAerobic), Graphics.COLOR_WHITE);
        center(dc, right, sx(h, 189), Graphics.FONT_SMALL, str(Rez.Strings.LabelAnaerobic), Graphics.COLOR_WHITE);
    }

    // Page 3: respiration, in the layout of the built-in Training Status page
    private function drawRespirationPage(dc as Graphics.Dc, s as Dictionary) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var left = sx(w, 78);
        var right = sx(w, 200);
        center(dc, w / 2, sx(h, 76), Graphics.FONT_SMALL, str(Rez.Strings.TitleRespiration), Graphics.COLOR_WHITE);
        center(dc, w / 2, sx(h, 117.5), Graphics.FONT_LARGE,
            DrawUtil.formatRate(s[:avgRate] as Float or Null) + " " + str(Rez.Strings.UnitBrpm), Graphics.COLOR_WHITE);
        center(dc, left, sx(h, 157.5), Graphics.FONT_SMALL, str(Rez.Strings.LabelMin), Graphics.COLOR_WHITE);
        center(dc, right, sx(h, 157.5), Graphics.FONT_SMALL, str(Rez.Strings.LabelMax), Graphics.COLOR_WHITE);
        center(dc, left, sx(h, 194.5), Graphics.FONT_MEDIUM,
            DrawUtil.formatRate(s[:minRate] as Float or Null), Graphics.COLOR_WHITE);
        center(dc, right, sx(h, 194.5), Graphics.FONT_MEDIUM,
            DrawUtil.formatRate(s[:maxRate] as Float or Null), Graphics.COLOR_WHITE);
    }

    //! Orange lungs icon in place of the built-in activity icon.
    private function drawActivityIcon(dc as Graphics.Dc, cx as Number, cy as Number, size as Number) as Void {
        dc.setColor(ICON_COLOR, Graphics.COLOR_TRANSPARENT);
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
        var x = sx(w, 8);
        var r = sx(w, 3.5);
        for (var i = 0; i < PAGES; i++) {
            var y = sx(h, 120 + 20 * i);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            if (i == page) {
                dc.fillCircle(x, y, r);
            } else {
                dc.drawCircle(x, y, r);
            }
        }
    }

    //! White arc next to the START button with a green check mark.
    private function drawStartHint(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var pen = sx(w, 4);
        dc.setPenWidth(pen);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (DrawUtil.isRound()) {
            dc.drawArc(w / 2, h / 2, sx(w, 135), Graphics.ARC_COUNTER_CLOCKWISE, 20, 40);
        }
        dc.setColor(CHECK_COLOR, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(sx(w, 229), sx(h, 81), sx(w, 234), sx(h, 87));
        dc.drawLine(sx(w, 234), sx(h, 87), sx(w, 246), sx(h, 75));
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

    function onSelect() as Boolean {
        var menu = new SummaryMenuView(_view);
        WatchUi.pushView(menu, new SummaryMenuDelegate(menu, _view), WatchUi.SLIDE_LEFT);
        return true;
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

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        _summary.drawPage(dc);

        var panelX = sx(w, 64);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(panelX, 0, w - panelX, h);

        var cy = sx(h, 139);
        var step = sx(h, 47.5);
        var textX = sx(w, 76);

        // Selection bar
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(sx(w, 67), cy - sx(h, 20), sx(w, 4), sx(h, 40));

        for (var i = 0; i < _ids.size(); i++) {
            var y = cy + (i - _focus) * step;
            if (y < -step || y > h + step) {
                continue;
            }
            var focused = i == _focus;
            dc.setColor(focused ? Graphics.COLOR_BLACK : 0x555555, Graphics.COLOR_TRANSPARENT);
            dc.drawText(textX, y, focused ? Graphics.FONT_LARGE : Graphics.FONT_SMALL, _labels[i],
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }
}

class SummaryMenuDelegate extends WatchUi.BehaviorDelegate {
    private var _menu as SummaryMenuView;
    private var _summary as SummaryView;

    function initialize(menu as SummaryMenuView, summary as SummaryView) {
        BehaviorDelegate.initialize();
        _menu = menu;
        _summary = summary;
    }

    function onNextPage() as Boolean {
        _menu.move(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        _menu.move(-1);
        return true;
    }

    function onSelect() as Boolean {
        var id = _menu.focusedId();
        var s = getModel().summary as Dictionary;
        if (id == :done) {
            finishSummary();
        } else if (id == :trainingEffect) {
            _summary.page = 1;
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
        } else if (id == :allStats) {
            showList(Rez.Strings.MenuAllStats, allStatsRows(s));
        } else if (id == :heartRate) {
            showList(Rez.Strings.MenuHeartRate, [
                [str(Rez.Strings.StatAvgHr), DrawUtil.formatNumber(s[:avgHr] as Number or Null)],
                [str(Rez.Strings.StatMaxHr), DrawUtil.formatNumber(s[:maxHr] as Number or Null)]
            ] as Array<Array<String>>);
        } else if (id == :laps) {
            showList(Rez.Strings.MenuLaps, lapRows());
        } else if (id == :delete) {
            StopMenu.confirmDelete();
        }
        return true;
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }

    private function str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    private function showList(title as ResourceId, rows as Array<Array<String>>) as Void {
        var view = new StatsListView(str(title), rows);
        WatchUi.pushView(view, new StatsListDelegate(view), WatchUi.SLIDE_LEFT);
    }

    private function te(value as Float or Null) as String {
        return value == null ? DrawUtil.EMPTY : value.format("%.1f");
    }

    private function allStatsRows(s as Dictionary) as Array<Array<String>> {
        var elapsed = s[:elapsedMs] as Number or Null;
        return [
            [str(Rez.Strings.StatTime), DrawUtil.formatDuration(s[:timeMs] as Number)],
            [str(Rez.Strings.StatElapsed), elapsed == null ? DrawUtil.EMPTY : DrawUtil.formatDuration(elapsed)],
            [str(Rez.Strings.StatAvgResp), DrawUtil.formatRate(s[:avgRate] as Float or Null)],
            [str(Rez.Strings.StatMinResp), DrawUtil.formatRate(s[:minRate] as Float or Null)],
            [str(Rez.Strings.StatMaxResp), DrawUtil.formatRate(s[:maxRate] as Float or Null)],
            [str(Rez.Strings.StatAvgHr), DrawUtil.formatNumber(s[:avgHr] as Number or Null)],
            [str(Rez.Strings.StatMaxHr), DrawUtil.formatNumber(s[:maxHr] as Number or Null)],
            [str(Rez.Strings.StatCalories), DrawUtil.formatNumber(s[:calories] as Number or Null)],
            [str(Rez.Strings.StatAerobic), te(s[:aerobicTe] as Float or Null)],
            [str(Rez.Strings.StatAnaerobic), te(s[:anaerobicTe] as Float or Null)],
            [str(Rez.Strings.StatLaps), (s[:laps] as Number).format("%d")]
        ] as Array<Array<String>>;
    }

    //! One row per lap: "Lap 2" over "1:23  6.5 brpm".
    private function lapRows() as Array<Array<String>> {
        var rows = [] as Array<Array<String>>;
        var laps = getModel().laps;
        var lapLabel = str(Rez.Strings.StatLap);
        var unit = str(Rez.Strings.UnitBrpm);
        for (var i = 0; i < laps.size(); i++) {
            var lap = laps[i];
            rows.add([
                lapLabel + " " + (lap[0] as Number).format("%d"),
                DrawUtil.formatDuration(lap[1] as Number) + "  " + DrawUtil.formatRate(lap[2] as Float or Null) + " " + unit
            ] as Array<String>);
        }
        return rows;
    }
}

//! Simple scrolling list of label / value pairs (All Stats, Heart Rate,
//! Laps): title at the top, three pairs per screen, UP/DOWN to scroll,
//! BACK to return to the menu.
class StatsListView extends WatchUi.View {
    const VISIBLE = 3;

    private var _title as String;
    private var _rows as Array<Array<String>>;
    private var _offset as Number = 0;

    function initialize(title as String, rows as Array<Array<String>>) {
        View.initialize();
        _title = title;
        _rows = rows;
    }

    function scroll(step as Number) as Void {
        var maxOffset = _rows.size() - VISIBLE;
        if (maxOffset < 0) {
            maxOffset = 0;
        }
        _offset += step;
        if (_offset < 0) {
            _offset = 0;
        } else if (_offset > maxOffset) {
            _offset = maxOffset;
        }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var justify = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        dc.drawText(cx, sx(h, 50), Graphics.FONT_SMALL, _title, justify);

        for (var i = 0; i < VISIBLE && _offset + i < _rows.size(); i++) {
            var row = _rows[_offset + i];
            var y = sx(h, 100 + 60 * i);
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, y - sx(h, 14), Graphics.FONT_XTINY, row[0], justify);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, y + sx(h, 10), Graphics.FONT_MEDIUM, row[1], justify);
        }
    }
}

class StatsListDelegate extends WatchUi.BehaviorDelegate {
    private var _view as StatsListView;

    function initialize(view as StatsListView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean {
        _view.scroll(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.scroll(-1);
        return true;
    }

    function onSelect() as Boolean {
        return true;
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}
