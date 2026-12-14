import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

//! Detail screens opened from the summary menu, matching the built-in
//! Cardio ones: white background, black text (black / white on AMOLED). Positions are measured on
//! a 280 x 280 reference screen and scaled with Layout.scale().
module SummaryStyle {
    const GAUGE_GREY = 0xA7A7A7;

    function clear(dc as Graphics.Dc) as Void {
        dc.setColor(Theme.uiText(), Theme.uiBg());
        dc.clear();
    }

    function text(dc as Graphics.Dc, x as Number, y as Number, font as Graphics.FontType,
            value as String, justify as Number) as Void {
        dc.setColor(Theme.uiText(), Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, value, justify | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //! Scroll arrows: up at rows 12-19, down at rows 260-267, 16 x 8 px.
    function arrows(dc as Graphics.Dc, up as Boolean, down as Boolean) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var half = Layout.scale(w, 8);
        var tall = Layout.scale(h, 8);
        dc.setColor(Theme.uiText(), Graphics.COLOR_TRANSPARENT);
        if (up) {
            var top = Layout.scale(h, 12);
            dc.fillPolygon([[cx - half, top + tall], [cx + half, top + tall], [cx, top]]);
        }
        if (down) {
            var top = Layout.scale(h, 260);
            dc.fillPolygon([[cx - half, top], [cx + half, top], [cx, top + tall]]);
        }
    }

    function formatTe(value as Float or Null) as String {
        return value == null ? DrawUtil.EMPTY : value.format("%.1f");
    }

    //! "0:01.44": time with hundredths under an hour.
    function formatHundredths(ms as Number) as String {
        if (ms >= 3600000) {
            return DrawUtil.formatDuration(ms);
        }
        var total = ms / 1000;
        return (total / 60).format("%d") + ":" + (total % 60).format("%02d") + "." + ((ms % 1000) / 10).format("%02d");
    }
}

//! Up/Down/Back handling shared by the detail screens.
class DetailDelegate extends WatchUi.BehaviorDelegate {
    private var _view as AllStatsView or TrainingEffectView or HeartRateZonesView or LapsView;

    function initialize(view as AllStatsView or TrainingEffectView or HeartRateZonesView or LapsView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean {
        _view.move(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.move(-1);
        return true;
    }

    //! START (or a tap) on the Laps list opens the selected lap's summary.
    //! START is handled in onKey: on some watches it doesn't arrive as
    //! onSelect.
    function onSelect() as Boolean {
        return false;
    }

    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        if (keyEvent.getKey() == WatchUi.KEY_ENTER) {
            openLap();
            return true;
        }
        return false;
    }

    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        openLap();
        return true;
    }

    private function openLap() as Void {
        if (_view instanceof LapsView) {
            (_view as LapsView).openSelected();
        }
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}

//! "Today" plus the start time, as on the built-in All Stats screen.
function allStatsTitle() as String {
    var title = WatchUi.loadResource(Rez.Strings.TitleToday) as String;
    var start = getModel().startMoment;
    if (start != null) {
        var t = Gregorian.info(start, Time.FORMAT_SHORT);
        title += " " + (t.hour as Number).format("%02d") + (t.min as Number).format("%02d");
    }
    return title;
}

//! All Stats. Built-in: title "Today 2201" (start time) with capitals
//! centered on row 58 and a 2 px rule on rows 77-78; rows 35 px apart,
//! labels right-aligned ending at x 138, values left-aligned from x 152.
//! First page: title + 4 rows from row 101.5; later pages: 5 rows from
//! row 66, starting with the last row of the previous page.
class AllStatsView extends WatchUi.View {
    private var _title as String;
    private var _rows as Array<Array<String>>;
    private var _page as Number = 0;
    // Rows on later pages and where they start; fewer, lower down, when
    // the Instinct subscreen covers the top (set in onUpdate).
    private var _later as Number = 5;
    private var _laterY as Number = 0;

    //! title: "Today 2201" for All Stats (see allStatsTitle()), "Lap 2" for a
    //! lap summary.
    function initialize(title as String, rows as Array<Array<String>>) {
        View.initialize();
        _rows = rows;
        _title = title;
    }

    //! Later pages scroll by four rows but never past the last five rows
    //! (a five-row lap summary's second page starts again at Time, as on
    //! the built-in screen).
    private function pageStart(page as Number) as Number {
        if (page == 0) {
            return 0;
        }
        var start = 3 + (page - 1) * (_later - 1);
        var last = _rows.size() - _later;
        if (start > last) {
            start = last;
        }
        return start < 0 ? 0 : start;
    }

    private function lastPage() as Number {
        var page = 0;
        while (pageStart(page) + (page == 0 ? 4 : _later) < _rows.size() && page < 50) {
            page += 1;
        }
        return page;
    }

    function move(step as Number) as Void {
        _page += step;
        if (_page < 0) {
            _page = 0;
        } else if (_page > lastPage()) {
            _page = lastPage();
        }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        SummaryStyle.clear(dc);

        var pitch = Layout.scale(h, 35);
        _laterY = Layout.scale(h, 66);
        _later = 5;
        var clear = Layout.subBottom() + pitch / 2;
        if (clear > _laterY) {
            _laterY = clear;
            _later = (Layout.scale(h, 252) - _laterY) / pitch + 1;
            if (_later > 5) {
                _later = 5;
            } else if (_later < 2) {
                _later = 2;
            }
        }
        if (_page > lastPage()) {
            _page = lastPage();
        }

        var first = pageStart(_page);
        var count = _page == 0 ? 4 : _later;
        var y0 = _page == 0 ? Layout.scale(h, 101.5) : _laterY;
        if (_page == 0 && clear > y0) {
            y0 = clear;
        }
        if (_page == 0) {
            var titleY = Layout.scale(h, 58);
            var pad = Layout.scale(h, 14);
            SummaryStyle.text(dc, Layout.cx(w, titleY - pad, titleY + pad, w / 2), titleY,
                DrawUtil.fitTextFont(dc, _title, Layout.room(w, titleY - pad, titleY + pad, w), Graphics.FONT_MEDIUM),
                _title, Graphics.TEXT_JUSTIFY_CENTER);
            dc.fillRectangle(0, Layout.scale(h, 77), w, Layout.scale(h, 2));
        }
        for (var i = 0; i < count && first + i < _rows.size(); i++) {
            var row = _rows[first + i];
            var y = y0 + pitch * i;
            // Shrink a label or value that would run off the round edge
            var labelRight = Layout.scale(w, 138);
            var valueLeft = Layout.scale(w, 152);
            var half = DrawUtil.widthAt(dc, y) / 2;
            var margin = Layout.scale(w, 4);
            var labelFont = DrawUtil.fitTextFont(dc, row[0], labelRight - (w / 2 - half) - margin, Graphics.FONT_SMALL);
            var valueRight = Layout.span(w, y - pitch / 2, y + pitch / 2)[1];
            if (w / 2 + half < valueRight) {
                valueRight = w / 2 + half;
            }
            var valueFont = DrawUtil.fitTextFont(dc, row[1], valueRight - valueLeft - margin, Graphics.FONT_SMALL);
            SummaryStyle.text(dc, labelRight, y, labelFont, row[0], Graphics.TEXT_JUSTIFY_RIGHT);
            SummaryStyle.text(dc, valueLeft, y, valueFont, row[1], Graphics.TEXT_JUSTIFY_LEFT);
        }
        SummaryStyle.arrows(dc, _page > 0, _page < lastPage());
    }
}

//! Training Effect: three pages.
//!   1. "TRAINING EFFECT" (row 57), aerobic / anaerobic values centered on
//!      row 134 in columns at x 81.5 and 198.5, labels on row 177
//!   2. "Aerobic" (row 58), value centered on row 110, two-line benefit
//!      text on rows 184 and 218, grey arc (r 137.5, 7 px, 172-209 deg)
//!   3. the same for Anaerobic
//! The down arrow is always shown.
class TrainingEffectView extends WatchUi.View {
    private var _page as Number = 0;

    function initialize() {
        View.initialize();
    }

    function move(step as Number) as Void {
        _page = ((_page + step) % 3 + 3) % 3;
        WatchUi.requestUpdate();
    }

    private function str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var center = Graphics.TEXT_JUSTIFY_CENTER;
        SummaryStyle.clear(dc);
        var s = getModel().summary as Dictionary;
        var aerobic = s[:aerobicTe] as Float or Null;
        var anaerobic = s[:anaerobicTe] as Float or Null;

        var pad = Layout.scale(h, 14);
        if (_page == 0) {
            var titleY = Layout.scale(h, 57);
            var title = str(Rez.Strings.TitleTrainingEffect);
            SummaryStyle.text(dc, Layout.cx(w, titleY - pad, titleY + pad, cx), titleY,
                DrawUtil.fitTextFont(dc, title, Layout.room(w, titleY - pad, titleY + pad, w), Graphics.FONT_TINY),
                title, center);
            bigValue(dc, Layout.scale(w, 81.5), Layout.scale(h, 110), Layout.scale(h, 158), Layout.scale(w, 100), SummaryStyle.formatTe(aerobic));
            bigValue(dc, Layout.scale(w, 198.5), Layout.scale(h, 110), Layout.scale(h, 158), Layout.scale(w, 100), SummaryStyle.formatTe(anaerobic));
            SummaryStyle.text(dc, Layout.scale(w, 81.5), Layout.scale(h, 177), Graphics.FONT_SMALL, str(Rez.Strings.LabelAerobic), center);
            SummaryStyle.text(dc, Layout.scale(w, 198.5), Layout.scale(h, 177), Graphics.FONT_SMALL, str(Rez.Strings.LabelAnaerobic), center);
        } else {
            var isAerobic = _page == 1;
            var value = isAerobic ? aerobic : anaerobic;
            var titleY = Layout.scale(h, 58);
            var title = str(isAerobic ? Rez.Strings.TitleAerobic : Rez.Strings.TitleAnaerobic);
            SummaryStyle.text(dc, Layout.cx(w, titleY - pad, titleY + pad, cx), titleY,
                DrawUtil.fitTextFont(dc, title, Layout.room(w, titleY - pad, titleY + pad, w), Graphics.FONT_MEDIUM),
                title, center);
            var top = Layout.scale(h, 86);
            var bottom = Layout.scale(h, 134);
            bigValue(dc, Layout.cx(w, top, bottom, cx), top, bottom, Layout.room(w, top, bottom, Layout.scale(w, 160)),
                SummaryStyle.formatTe(value));
            var lines = benefit(value, isAerobic);
            SummaryStyle.text(dc, cx, Layout.scale(h, 184), Graphics.FONT_MEDIUM, lines[0], center);
            SummaryStyle.text(dc, cx, Layout.scale(h, 218), Graphics.FONT_MEDIUM, lines[1], center);
            if (DrawUtil.isRound()) {
                dc.setColor(Theme.ink(SummaryStyle.GAUGE_GREY, Theme.uiText()), Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(Layout.scale(w, 7));
                dc.drawArc(w / 2, h / 2, Layout.scale(w, 137.5) - Layout.scale(w, 3.5), Graphics.ARC_COUNTER_CLOCKWISE, 172, 209);
                dc.setPenWidth(1);
            }
        }
        SummaryStyle.arrows(dc, false, true);
    }

    private function bigValue(dc as Graphics.Dc, x as Number, top as Number, bottom as Number,
            maxW as Number, text as String) as Void {
        var font = DrawUtil.fitFont(dc, text, maxW, bottom - top);
        SummaryStyle.text(dc, x, (top + bottom) / 2, font, text, Graphics.TEXT_JUSTIFY_CENTER);
    }

    //! Garmin's training effect bands, as two lines of text.
    private function benefit(value as Float or Null, aerobic as Boolean) as Array<String> {
        var v = value == null ? 0.0 : value;
        var ids;
        if (v < 1.0) {
            ids = [aerobic ? Rez.Strings.TeNoAerobic : Rez.Strings.TeNoAnaerobic, Rez.Strings.TeBenefit2];
        } else if (v < 2.0) {
            ids = [Rez.Strings.TeMinor1, Rez.Strings.TeBenefit2];
        } else if (v < 3.0) {
            ids = [Rez.Strings.TeMaintaining1, null];
        } else if (v < 4.0) {
            ids = [Rez.Strings.TeImproving1, null];
        } else if (v < 5.0) {
            ids = [Rez.Strings.TeHighly1, Rez.Strings.TeImproving2];
        } else {
            ids = [Rez.Strings.TeOverreaching1, null];
        }
        // A null second id means a one-line description.
        return [str(ids[0] as ResourceId), ids[1] == null ? "" : str(ids[1] as ResourceId)] as Array<String>;
    }
}

//! Heart rate: red heart + average ("68 bpm") centered on row 46; time in
//! zones 5 (top) to 1 on rows 92-224, 33 px apart, right-aligned so the
//! widest starts at x 46; a 1 px vertical line 7 px after the widest time
//! (x 87 for "0:00", x 98 for "17:51"), from row 76 to 244; a bar per zone
//! starting 2 px after the line, 25 px tall, in the zone colour (5 red
//! #FF0000, 4 orange #FF5500, 3 green #00FF00, 2 blue #00AAFF, 1 grey
//! #AAAAAA), scaled so the longest ends at x 255; any time in a zone shows
//! at least a 2 px bar.
class HeartRateZonesView extends WatchUi.View {
    function initialize() {
        View.initialize();
    }

    function move(step as Number) as Void {
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        SummaryStyle.clear(dc);
        var m = getModel();
        var s = m.summary as Dictionary;

        // Header: heart icon and average heart rate
        var text = DrawUtil.formatNumber(s[:avgHr] as Number or Null) + " "
            + (WatchUi.loadResource(Rez.Strings.UnitBpm) as String);
        var font = Graphics.FONT_SMALL;
        var heart = Layout.scale(h, 22);
        var textW = dc.getTextWidthInPixels(text, font);
        var y = Layout.scale(h, 45);
        var left = Layout.cx(w, y - heart, y + heart, w / 2) - (heart + Layout.scale(w, 9) + textW) / 2;
        DrawUtil.drawHeart(dc, left + heart / 2, y - heart / 16, heart, Theme.ink(Graphics.COLOR_RED, Theme.uiText()));
        SummaryStyle.text(dc, left + heart + Layout.scale(w, 9), y, font, text, Graphics.TEXT_JUSTIFY_LEFT);

        // Zone rows
        var colors = [Graphics.COLOR_RED, Graphics.COLOR_ORANGE, Graphics.COLOR_GREEN,
            Graphics.COLOR_BLUE, Graphics.COLOR_LT_GRAY];
        var labels = new [5];
        var longest = 0.0;
        var widest = 0;
        for (var i = 0; i < 5; i++) {
            var secs = m.zoneSecs[4 - i];  // zone 5 at the top
            if (secs > longest) {
                longest = secs;
            }
            labels[i] = DrawUtil.formatDuration((secs * 1000).toNumber());
            var tw = dc.getTextWidthInPixels(labels[i] as String, Graphics.FONT_SMALL);
            if (tw > widest) {
                widest = tw;
            }
        }
        var textRight = Layout.scale(w, 46) + widest;
        var lineX = textRight + Layout.scale(w, 7);
        var barX = lineX + Layout.scale(w, 2);
        var barMax = Layout.scale(w, 255) - barX;
        for (var i = 0; i < 5; i++) {
            var rowY = Layout.scale(h, 92 + 33 * i);
            var secs = m.zoneSecs[4 - i];
            SummaryStyle.text(dc, textRight, rowY, Graphics.FONT_SMALL, labels[i] as String,
                Graphics.TEXT_JUSTIFY_RIGHT);
            if (secs > 0 && longest > 0) {
                var len = (barMax * secs / longest + 0.5).toNumber();
                if (len < 2) {
                    len = 2;
                }
                dc.setColor(Theme.ink(colors[i] as Number, Theme.uiText()), Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(barX, rowY - Layout.scale(h, 12.5), len, Layout.scale(h, 25));
            }
        }
        dc.setColor(Theme.uiText(), Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(lineX, Layout.scale(h, 76), Layout.thickness(w, 1), Layout.scale(h, 168));
    }
}

//! Laps. Built-in: stopwatch icon at x 121.5 and red heart at x 205.5,
//! centered on row 38.5; up to 6 laps visible, rows 29 px apart with text
//! centered from row 71.5; lap number right-aligned to x 72, time (tenths)
//! centered on x 131.5, average heart rate right-aligned to x 228. The
//! selected lap has a pill outline (x 28-251, 28 px tall). UP/DOWN move the
//! selection; the list scrolls to keep it visible, with an up arrow when
//! laps are hidden above and a down arrow when laps are hidden below.
class LapsView extends WatchUi.View {
    const VISIBLE = 6;

    private var _selected as Number = 0;
    private var _top as Number = 0;
    // Rows that fit: fewer when the list moves down below the Instinct
    // subscreen (set in onUpdate).
    private var _visible as Number = VISIBLE;

    function initialize() {
        View.initialize();
    }

    function move(step as Number) as Void {
        var n = getModel().laps.size();
        _selected += step;
        if (_selected > n - 1) {
            _selected = n - 1;
        }
        if (_selected < 0) {
            _selected = 0;
        }
        if (_selected < _top) {
            _top = _selected;
        }
        keepVisible();
        WatchUi.requestUpdate();
    }

    private function keepVisible() as Void {
        if (_selected > _top + _visible - 1) {
            _top = _selected - _visible + 1;
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        SummaryStyle.clear(dc);

        // Below the Instinct subscreen, the header and list move down
        var dy = 0;
        var headerTop = Layout.scale(h, 28);
        if (Layout.subBottom() > headerTop) {
            dy = Layout.subBottom() - headerTop + Layout.scale(h, 4);
        }
        var pitch = Layout.scale(h, 29);
        var firstY = Layout.scale(h, 71.5) + dy;
        _visible = (Layout.scale(h, 252) - firstY) / pitch + 1;
        if (_visible > VISIBLE) {
            _visible = VISIBLE;
        } else if (_visible < 1) {
            _visible = 1;
        }
        keepVisible();

        drawStopwatch(dc, Layout.scale(w, 121.5), Layout.scale(h, 38.5) + dy, Layout.scale(h, 18));
        var heart = Layout.scale(h, 17);
        DrawUtil.drawHeart(dc, Layout.scale(w, 205.5), Layout.scale(h, 38) + dy - heart / 16, heart,
            Theme.ink(Graphics.COLOR_RED, Theme.uiText()));

        var laps = getModel().laps;
        for (var i = 0; i < _visible && _top + i < laps.size(); i++) {
            var lap = laps[_top + i];
            var y = firstY + pitch * i;
            if (_top + i == _selected) {
                dc.setColor(Theme.uiText(), Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(Layout.thickness(w, 2));
                dc.drawRoundedRectangle(Layout.scale(w, 28), y - Layout.scale(h, 13.5), Layout.scale(w, 224), Layout.scale(h, 28), Layout.scale(h, 13));
                dc.setPenWidth(1);
            }
            SummaryStyle.text(dc, Layout.scale(w, 72), y, Graphics.FONT_SMALL,
                (lap[0] as Number).format("%d"), Graphics.TEXT_JUSTIFY_RIGHT);
            SummaryStyle.text(dc, Layout.scale(w, 131.5), y, Graphics.FONT_SMALL,
                DrawUtil.formatDurationTenths(lap[1] as Number), Graphics.TEXT_JUSTIFY_CENTER);
            SummaryStyle.text(dc, Layout.scale(w, 228), y, Graphics.FONT_SMALL,
                DrawUtil.formatNumber(lap[3] as Number or Null), Graphics.TEXT_JUSTIFY_RIGHT);
        }
        SummaryStyle.arrows(dc, _top > 0, _top + _visible < laps.size());
    }

    //! Lap summary in the All Stats layout: "Lap 2" with Time, Calories,
    //! Avg. HR, Max. HR and Avg. Resp. BACK returns to this list.
    function openSelected() as Void {
        var laps = getModel().laps;
        if (_selected >= laps.size()) {
            return;
        }
        var lap = laps[_selected];
        var bpm = " " + str(Rez.Strings.UnitBpm);
        var rows = [
            [str(Rez.Strings.StatTime), SummaryStyle.formatHundredths(lap[1] as Number)],
            [str(Rez.Strings.StatCalories), DrawUtil.formatNumber(lap[5] as Number or Null) + " " + str(Rez.Strings.UnitCalories)],
            [str(Rez.Strings.StatAvgHr), DrawUtil.formatNumber(lap[3] as Number or Null) + bpm],
            [str(Rez.Strings.StatMaxHr), DrawUtil.formatNumber(lap[4] as Number or Null) + bpm],
            [str(Rez.Strings.StatAvgResp), DrawUtil.formatRate(lap[2] as Float or Null) + " " + str(Rez.Strings.UnitBrpm)]
        ] as Array<Array<String>>;
        var view = new AllStatsView(str(Rez.Strings.StatLapTitle) + " " + (lap[0] as Number).format("%d"), rows);
        WatchUi.pushView(view, new DetailDelegate(view), WatchUi.SLIDE_LEFT);
    }

    private function str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    private function drawStopwatch(dc as Graphics.Dc, cx as Number, cy as Number, size as Number) as Void {
        var r = size * 7 / 16;
        dc.setColor(Theme.uiText(), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(size / 9 < 1 ? 1 : size / 9);
        dc.drawCircle(cx, cy + size / 16, r);
        dc.drawLine(cx, cy + size / 16, cx + r / 2, cy - r / 3);
        dc.setPenWidth(1);
        dc.fillRectangle(cx - size / 8, cy - size / 2, size / 4, size / 10);
    }
}
