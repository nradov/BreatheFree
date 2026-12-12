import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! The activity screens: pre-start, the data screen, and the lap banner.
//! Styled after the built-in activity profiles: white background, black
//! labels and values, fields separated by orange lines.
class DataView extends WatchUi.View {
    // Colors sampled from the built-in Cardio data screen: white background,
    // black labels and values, orange separator lines.
    const COLOR_BG = Graphics.COLOR_WHITE;
    const COLOR_TEXT = Graphics.COLOR_BLACK;
    const COLOR_SEPARATOR = 0xBF6B3D;
    // Battery fill in the start banner (sampled: 0,173,0).
    const COLOR_BATTERY = Graphics.COLOR_DK_GREEN;

    private var _s as Dictionary<Symbol, String> = {} as Dictionary<Symbol, String>;

    function initialize() {
        View.initialize();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _s = {
            :timer => str(Rez.Strings.LabelTimer),
            :resp => str(Rez.Strings.LabelRespRate),
            :hr => str(Rez.Strings.LabelHeartRate),
            :stress => str(Rez.Strings.LabelStress),
            :lapTime => str(Rez.Strings.LabelLapTime),
            :totalTime => str(Rez.Strings.LabelTotalTime),
            :stopped => str(Rez.Strings.LabelStopped),
            :lap => str(Rez.Strings.LabelLap),
            :options => str(Rez.Strings.HintOptions)
        };
    }

    private function str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    private function label(key as Symbol) as String {
        var value = _s[key];
        return value == null ? "" : value;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(COLOR_TEXT, COLOR_BG);
        dc.clear();
        var m = getModel();
        if (m.state == STATE_READY) {
            drawReady(dc, m);
        } else if (DrawUtil.before(m.lapAlertUntil)) {
            drawLapAlert(dc, m);
        } else {
            drawDataScreen(dc, m);
        }
    }

    // ------------------------------------------------------------------
    // Pre-start screen
    // ------------------------------------------------------------------

    //! Like the built-in profiles: the data screen is already showing, under
    //! a black banner at the top that alternates every few seconds between
    //! battery + sensor status and an "Options" hint for the UP button.
    private function drawReady(dc as Graphics.Dc, m as ActivityModel) as Void {
        drawDataScreen(dc, m);

        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        // Banner: black band across the top with a straight lower edge.
        // Proportions are measured from the built-in Cardio start screen
        // (edge at 32% of the height).
        var edge = (h * 0.32).toNumber();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.fillRectangle(0, 0, w, edge);

        if (DrawUtil.phase(BANNER_MS, 2) == 0) {
            drawStatus(dc, m, cx, h);
        } else {
            // Up arrow + "Options", one line centered at 12% of the height
            var text = label(:options);
            var font = Graphics.FONT_MEDIUM;
            var textW = dc.getTextWidthInPixels(text, font);
            var size = (h * 0.035).toNumber();  // arrow half-width
            if (size < 3) {
                size = 3;
            }
            var y = (h * 0.12).toNumber();
            var left = cx - (textW + size * 2 + 2) / 2;
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[left, y + size / 2], [left + size * 2, y + size / 2], [left + size, y - size]]);
            dc.drawText(left + size * 2 + 2, y, font, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    const BANNER_MS = 3000;

    //! Battery level, then the connected-sensor icons (heart rate). The
    //! heart flashes while heart rate is still being found.
    private function drawStatus(dc as Graphics.Dc, m as ActivityModel, cx as Number, h as Number) as Void {
        var battery = System.getSystemStats().battery;
        var pct = (battery + 0.5).toNumber();
        var text = pct.format("%d") + "%";
        var font = Graphics.FONT_TINY;
        var textW = dc.getTextWidthInPixels(text, font);

        // Battery icon and percentage on one line centered at 11% of the
        // height; the icon is about 9% of the width.
        var bw = (h * 0.086).toNumber();
        var bh = (h * 0.05).toNumber();
        if (bh < 6) {
            bh = 6;
        }
        var gap = 5;
        var y = (h * 0.115).toNumber();
        var left = cx - (bw + 3 + gap + textW) / 2;
        var top = y - bh / 2;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(left, top, bw, bh);
        dc.fillRectangle(left + bw, top + bh / 4, 3, bh / 2);
        var fill = ((bw - 4) * battery / 100.0).toNumber();
        if (fill > 0) {
            dc.setColor(battery <= 15 ? Graphics.COLOR_RED : COLOR_BATTERY, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(left + 2, top + 2, fill, bh - 4);
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left + bw + 3 + gap, y, font, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        // Sensor icons on a second line centered at 21% of the height
        var found = m.hasHeartRate();
        var visible = found || DrawUtil.phase(1000, 2) == 0;
        if (visible) {
            var size = (h * 0.086).toNumber();
            DrawUtil.drawHeart(dc, cx, (h * 0.21).toNumber(), size,
                found ? Graphics.COLOR_WHITE : Graphics.COLOR_LT_GRAY);
        }
    }

    // ------------------------------------------------------------------
    // Data screen: the built-in 4-field layout, measured from the Cardio
    // profile on a 280 x 280 screen (fractions of the screen height):
    //
    //            RESP RATE            top field (under the start banner)
    //   ----------------------------  line at 0.355
    //       TIMER    |   STRESS       labels 0.414, values centered 0.53
    //   ----------------------------  line at 0.643
    //          HEART RATE             label 0.679
    //              NN                 value centered 0.85
    // ------------------------------------------------------------------

    private function drawDataScreen(dc as Graphics.Dc, m as ActivityModel) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var text = COLOR_TEXT;

        var y1 = (h * 0.355).toNumber();
        var y2 = (h * 0.643).toNumber();

        // Separator lines (2 px): two across, one between the middle fields
        dc.setColor(COLOR_SEPARATOR, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine(0, y1, w, y1);
        dc.drawLine(0, y2, w, y2);
        dc.drawLine(cx, y1, cx, y2);
        dc.setPenWidth(1);

        // Top: respiration rate
        var topTop = (h * 0.13).toNumber();
        DrawUtil.drawField(dc, cx, label(:resp), (h * 0.09).toNumber(),
            DrawUtil.formatRate(m.respRate), [topTop, y1 - 2],
            DrawUtil.widthAt(dc, topTop) - 16, text, text);

        // Middle left: timer. While stopped the label reads STOPPED and the
        // value flashes, as on the built-in activities.
        var halfW = DrawUtil.widthAt(dc, y1) / 2;
        var midLabelY = (h * 0.414).toNumber();
        var midBand = [(h * 0.455).toNumber(), (h * 0.61).toNumber()];
        var leftX = cx - halfW / 2 - 1;
        var paused = m.state == STATE_PAUSED;
        DrawUtil.drawField(dc, leftX, paused ? label(:stopped) : label(:timer), midLabelY,
            "", midBand, halfW - 8, paused ? Graphics.COLOR_RED : text, text);
        if (!(paused && DrawUtil.phase(1000, 2) == 1)) {
            drawTimer(dc, m, leftX, midBand, halfW - 8);
        }

        // Middle right: stress
        DrawUtil.drawField(dc, cx + halfW / 2 + 1, label(:stress), midLabelY,
            DrawUtil.formatNumber(m.stressScore), midBand, halfW - 8, text, text);

        // Bottom: heart rate, label above a large value
        var botTop = (h * 0.72).toNumber();
        var hrText = m.hasHeartRate() ? DrawUtil.formatNumber(m.heartRate) : "--";
        DrawUtil.drawField(dc, cx, label(:hr), (h * 0.679).toNumber(), hrText,
            [botTop, (h * 0.98).toNumber()], DrawUtil.widthAt(dc, (h * 0.85).toNumber()) - 8, text, text);
    }

    //! Timer value like the built-in field: "0:00" with the hundredths as a
    //! small superscript. The hundredths are shown only while the timer is
    //! not running, because the screen redraws once a second.
    private function drawTimer(dc as Graphics.Dc, m as ActivityModel, cx as Number,
            band as Array<Number>, maxW as Number) as Void {
        var ms = m.timerMs();
        var main = DrawUtil.formatDuration(ms);
        var sup = (m.state != STATE_RECORDING && ms < 3600000) ? ((ms % 1000) / 10).format("%02d") : "";
        var supFont = Graphics.FONT_XTINY;
        var supW = sup.length() > 0 ? dc.getTextWidthInPixels(sup, supFont) + 1 : 0;
        var top = band[0];
        var bottom = band[1];
        var font = DrawUtil.fitFont(dc, main, maxW - supW, bottom - top);
        var mainW = dc.getTextWidthInPixels(main, font);
        var cy = (top + bottom) / 2;
        var left = cx - (mainW + supW) / 2;
        dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left, cy, font, main, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        if (supW > 0) {
            dc.drawText(left + mainW + 1, top, supFont, sup, Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    // ------------------------------------------------------------------
    // Lap banner
    // ------------------------------------------------------------------

    //! Like the built-in lap banner: lap number, then the last lap time
    //! and the total time.
    private function drawLapAlert(dc as Graphics.Dc, m as ActivityModel) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var justify = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var text = COLOR_TEXT;

        dc.setColor(text, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.15).toNumber(), Graphics.FONT_SMALL,
            label(:lap) + " " + m.lapAlertNumber.format("%d"), justify);

        var y1 = (h * 0.24).toNumber();
        var mid = (h * 0.58).toNumber();
        dc.setColor(COLOR_SEPARATOR, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine(0, y1, w, y1);
        dc.drawLine(0, mid, w, mid);
        dc.setPenWidth(1);

        DrawUtil.drawField(dc, cx, label(:lapTime), y1 + (h * 0.05).toNumber(),
            DrawUtil.formatDuration(m.lapAlertTimeMs),
            [y1 + (h * 0.09).toNumber(), mid - 2], DrawUtil.widthAt(dc, y1) - 20, text, text);

        var bottom = (h * 0.86).toNumber();
        DrawUtil.drawField(dc, cx, label(:totalTime), (h * 0.9).toNumber(),
            DrawUtil.formatDuration(m.lapAlertTotalMs),
            [mid + 2, bottom], DrawUtil.widthAt(dc, bottom) - 20, text, text);
    }
}
