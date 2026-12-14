import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! The activity screens: pre-start, the data screen, and the lap banner.
//! Styled after the built-in activity profiles: white background, black
//! labels and values, fields separated by orange lines.
class DataView extends WatchUi.View {
    // Colors sampled from the built-in Cardio data screen: background and
    // text from Theme (white/black by default, black/white on AMOLED or with
    // Background Color set to Black), orange separator lines.
    const COLOR_SEPARATOR = 0xBF6B3D;
    // Battery fill in the start banner (sampled: 0,173,0).
    const COLOR_BATTERY = Graphics.COLOR_DK_GREEN;
    // Start arrow fill (see drawFlash)
    const COLOR_START_ARROW = 0x55AA55;
    // Lap number on the lap banner (sampled: 173,173,173).
    const COLOR_LAP_NUMBER = 0xADADAD;

    // Labels, loaded once
    private var _s as Dictionary<Symbol, String>;

    function initialize() {
        View.initialize();
        _s = {
            :timer => str(Rez.Strings.LabelTimer),
            :resp => str(Rez.Strings.LabelRespRate),
            :respShort => str(Rez.Strings.LabelRespShort),
            :hr => str(Rez.Strings.LabelHeartRate),
            :stress => str(Rez.Strings.LabelStress),
            :options => str(Rez.Strings.HintOptions)
        };
    }

    // Live screen: the model's tick redraws it when something changes
    function onShow() as Void {
        getModel().liveView = true;
    }

    function onHide() as Void {
        getModel().liveView = false;
    }

    private function str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    private function label(key as Symbol) as String {
        var value = _s[key];
        return value == null ? "" : value;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Theme.dataText(), Theme.dataBg());
        dc.clear();
        var m = getModel();
        if (m.state == STATE_READY) {
            drawReady(dc, m);
        } else if (DrawUtil.before(m.lapAlertUntil)) {
            drawLapAlert(dc, m);
        } else {
            drawDataScreen(dc, m, true);
        }
        drawSubscreen(dc, m);
        if (DrawUtil.before(m.flashUntil)) {
            drawFlash(dc, m.flashKind);
        }
    }

    //! Instinct subscreen: heart rate, white on black.
    private function drawSubscreen(dc as Graphics.Dc, m as ActivityModel) as Void {
        var s = Layout.subscreen();
        if (s == null) {
            return;
        }
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.fillRectangle(s[0], s[1], s[2], s[3]);
        var cx = s[0] + s[2] / 2;
        var cy = s[1] + s[3] / 2;
        var heart = s[3] / 4;
        DrawUtil.drawHeart(dc, cx, cy - s[3] / 5, heart, Graphics.COLOR_WHITE);
        var text = m.hasHeartRate() ? DrawUtil.formatNumber(m.heartRate) : DrawUtil.EMPTY;
        var font = DrawUtil.fitFont(dc, text, s[2] * 7 / 10, s[3] / 3);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy + s[3] / 7, font, text,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //! Large icon flashed for a moment on start (green right arrow) and
    //! stop (red square), as on the built-in profiles. Built-in stop icon on
    //! a 280 px screen: #FF0000 square at x/y 100-179 (80 px) inside a 4 px
    //! black border. The start arrow uses the same box and border.
    private function drawFlash(dc as Graphics.Dc, kind as Number) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var fg = Theme.dataText();
        if (kind == FLASH_STOP) {
            var side = Layout.scale(w, 80);
            var border = Layout.thickness(w, 4);
            var left = (w - side) / 2;
            var top = (h - side) / 2;
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(left - border, top - border, side + 2 * border, side + 2 * border);
            dc.setColor(Theme.ink(0xFF0000, fg), Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(left, top, side, side);
        } else if (kind == FLASH_START) {
            // Measured from a photo of the built-in start arrow on a 280 px
            // screen: a right-pointing triangle with its flat side at x 91
            // (rows 100-191) and its tip at (178, 145.5), a black outline
            // about 3.5 px wide, filled with a muted green (MIP palette
            // 0x55AA55; the photo reads about 137,157,122).
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[Layout.scale(w, 91), Layout.scale(h, 100)], [Layout.scale(w, 91), Layout.scale(h, 191)],
                [Layout.scale(w, 178), Layout.scale(h, 145.5)]]);
            dc.setColor(Theme.ink(COLOR_START_ARROW, fg), Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[Layout.scale(w, 94.5), Layout.scale(h, 105.8)], [Layout.scale(w, 94.5), Layout.scale(h, 185.2)],
                [Layout.scale(w, 170.4), Layout.scale(h, 145.5)]]);
        }
    }

    // ------------------------------------------------------------------
    // Pre-start screen
    // ------------------------------------------------------------------

    //! Like the built-in profiles: the data screen is already showing, under
    //! a black banner at the top. Measured from the built-in Cardio start
    //! screen on a 280 x 280 reference screen (pixel values in comments):
    //!   - banner bottom edge at row 89
    //!   - line 1 alternates between the battery (icon + percentage) and
    //!     "\u25B2 Options"
    //!   - line 2, always shown: the sensor icons, flashing while searching
    //! Text is placed with VCENTER at the measured cap-height center; on
    //! this device VCENTER lands within a pixel of the cap center.
    private function drawReady(dc as Graphics.Dc, m as ActivityModel) as Void {
        drawDataScreen(dc, m, false);

        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        // Banner: rows 0-88 black
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.fillRectangle(0, 0, w, Layout.scale(h, 89));

        var line = m.forceBanner;
        if (line == null) {
            line = DrawUtil.phase(BANNER_MS, 2);
        }
        if (line == 0) {
            drawBattery(dc, w, h);
        } else {
            drawOptions(dc, Layout.cx(w, Layout.scale(h, 20), Layout.scale(h, 40), cx), w, h);
        }

        // Line 2: sensor icons, 25 px tall, centered on row 59. BreatheFree
        // only uses the heart-rate sensor. Like the built-in icons, it
        // flashes while the sensor is searching and stays on once found.
        if (m.hasHeartRate() || DrawUtil.phase(1000, 2) == 0) {
            // drawHeart's shape is 0.875 x size tall and its visual center
            // sits size / 16 below cy.
            var size = (Layout.scale(h, 25) / 0.875).toNumber();
            var heartY = Layout.scale(h, 59);
            DrawUtil.drawHeart(dc, Layout.cx(w, heartY - size / 2, heartY + size / 2, cx),
                heartY - size / 16, size, Graphics.COLOR_WHITE);
        }
    }

    const BANNER_MS = 3000;

    //! Battery line. Built-in: 30 x 15 icon at x 105-134, y 25-39, 1 px
    //! white outline, 1 px black gap, green fill (rows 27-37); 1 x 9 px nub
    //! at x 136 after a 1 px gap; percentage (15 px digits) starting at
    //! x 147. The icon's left edge stays fixed whatever the text width.
    private function drawBattery(dc as Graphics.Dc, w as Number, h as Number) as Void {
        var battery = System.getSystemStats().battery;
        var text = (battery + 0.5).toNumber().format("%d") + "%";

        var left = Layout.scale(w, 105);
        var top = Layout.scale(h, 25);
        var bw = Layout.scale(w, 30);
        var bh = Layout.scale(h, 15);
        var nubH = Layout.scale(h, 9);
        var nubW = Layout.scale(w, 1);
        if (nubW < 1) {
            nubW = 1;
        }
        var textX = Layout.scale(w, 147);
        // Clear of the Instinct subscreen: center icon + text in the free space
        var sp = Layout.span(w, top, top + bh);
        if (sp[1] < w) {
            var groupW = textX - left + dc.getTextWidthInPixels(text, Graphics.FONT_TINY);
            var newLeft = (sp[0] + sp[1]) / 2 - groupW / 2;
            textX += newLeft - left;
            left = newLeft;
        }

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(left, top, bw, bh);
        var gap = Layout.thickness(w, 1);
        dc.fillRectangle(left + bw + gap, top + (bh - nubH) / 2, nubW, nubH);
        // Fill inset by the 1 px outline plus a 1 px gap on each side
        var inset = 2 * gap;
        var fill = ((bw - 2 * inset) * battery / 100.0 + 0.5).toNumber();
        if (fill > 0) {
            dc.setColor(Theme.ink(battery <= 15 ? Graphics.COLOR_RED : COLOR_BATTERY, Graphics.COLOR_WHITE),
                Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(left + inset, top + inset, fill, bh - 2 * inset);
        }

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(textX, top + bh / 2, Graphics.FONT_TINY, text,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //! "Options" line. Built-in: 17 x 8 px up arrow (x 93-109, y 27-34),
    //! 2 px gap, then "Options" with 18 px capitals (rows 22-39); the whole
    //! line centered horizontally. Touch watches without an UP button reach
    //! options by swiping right, so the arrow points right there.
    private function drawOptions(dc as Graphics.Dc, cx as Number, w as Number, h as Number) as Void {
        var text = label(:options);
        var font = Graphics.FONT_SMALL;
        var textW = dc.getTextWidthInPixels(text, font);
        var up = Theme.hasUpButton();
        var aw = up ? Layout.scale(w, 17) : Layout.scale(w, 8);
        var ah = up ? Layout.scale(h, 8) : Layout.scale(h, 17);
        var gap = Layout.scale(w, 2);
        var left = cx - (aw + gap + textW) / 2;
        var capCenter = Layout.scale(h, 30);  // rows 22-39
        var aTop = capCenter - ah / 2;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (up) {
            dc.fillPolygon([[left, aTop + ah], [left + aw, aTop + ah], [left + aw / 2, aTop]]);
        } else {
            dc.fillPolygon([[left, aTop], [left, aTop + ah], [left + aw, capCenter]]);
        }
        dc.drawText(left + aw + gap, capCenter, font, text,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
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

    //! showTop: false under the start banner, which covers the top field
    //! (on small screens its value would peek out below the banner).
    private function drawDataScreen(dc as Graphics.Dc, m as ActivityModel, showTop as Boolean) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var text = Theme.dataText();

        var y1 = (h * 0.355).toNumber();
        var y2 = (h * 0.643).toNumber();

        // Separator lines (2 px): two across, one between the middle fields
        dc.setColor(Theme.ink(COLOR_SEPARATOR, text), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(Layout.thickness(w, 2));
        dc.drawLine(0, y1, w, y1);
        dc.drawLine(0, y2, w, y2);
        var stress = m.stressSupported();
        if (stress) {
            dc.drawLine(cx, y1, cx, y2);
        }
        dc.setPenWidth(1);

        // Top: respiration rate. Built-in: label capitals on rows 28-38,
        // value centered on row 70.
        // Value digit rows measured on the built-in Cardio screen (280 px
        // reference screen): top 46-94 and bottom 202-250 (49 px digits), middle 131-166
        // (36 px digits).
        var topTop = Layout.scale(h, 46);
        var topBottom = Layout.scale(h, 95);
        var labelTop = Layout.scale(h, 26);
        if (showTop) {
            // "RESP." where "RESP. RATE" doesn't fit (beside the Instinct
            // subscreen)
            var respLabel = label(:resp);
            if (dc.getTextWidthInPixels(respLabel, Graphics.FONT_XTINY) > Layout.room(w, labelTop, topBottom, w)) {
                respLabel = label(:respShort);
            }
            DrawUtil.drawField(dc, Layout.cx(w, labelTop, topBottom, cx), respLabel, Layout.scale(h, 33),
                DrawUtil.formatRateWhole(m.respRate), [topTop, topBottom],
                Layout.room(w, labelTop, topBottom, DrawUtil.widthAt(dc, topTop) - Layout.scale(w, 16)), text, text);
        }

        // Middle: timer on the left and stress on the right, or the timer
        // across the whole row (3-field layout) on watches without stress.
        var rowW = DrawUtil.widthAt(dc, y1);
        var halfW = rowW / 2;
        // Labels keep clear of the lines and values keep clear of the
        // labels on watches with taller small fonts than the reference screen (fēnix 5
        // Plus series); the value band shrinks instead.
        var cap = DrawUtil.digitHeight(dc, Graphics.FONT_XTINY);
        var gap = Layout.scale(h, 4);
        if (gap < 2) {
            gap = 2;
        }
        var midLabelY = (h * 0.414).toNumber();
        if (midLabelY < y1 + gap + cap / 2) {
            midLabelY = y1 + gap + cap / 2;
        }
        // Below the Instinct subscreen, which can reach the middle row
        if (midLabelY < Layout.subBottom() + cap / 2) {
            midLabelY = Layout.subBottom() + cap / 2;
        }
        var midBand = [Layout.scale(h, 131), Layout.scale(h, 167)];
        if (midBand[0] < midLabelY + cap / 2 + gap) {
            midBand[0] = midLabelY + cap / 2 + gap;
        }
        var leftX = stress ? cx - halfW / 2 : cx;
        var midW = stress ? halfW - Layout.scale(w, 8) : rowW - Layout.scale(w, 16);
        DrawUtil.drawField(dc, leftX, label(:timer), midLabelY, "", midBand, midW, text, text);
        DrawUtil.drawTimerValue(dc, m.timerMs(), m.state != STATE_RECORDING, leftX, midBand,
            midW, Theme.dataText());

        if (stress) {
            DrawUtil.drawField(dc, cx + halfW / 2, label(:stress), midLabelY,
                DrawUtil.formatNumber(m.stressScore), midBand, midW, text, text);
        }

        // Bottom: heart rate, label above a large value
        var botLabelY = (h * 0.679).toNumber();
        if (botLabelY < y2 + gap + cap / 2) {
            botLabelY = y2 + gap + cap / 2;
        }
        var botTop = Layout.scale(h, 202);
        if (botTop < botLabelY + cap / 2 + gap) {
            botTop = botLabelY + cap / 2 + gap;
        }
        var botBottom = Layout.scale(h, 251);
        var hrText = m.hasHeartRate() ? DrawUtil.formatNumber(m.heartRate) : DrawUtil.EMPTY;
        DrawUtil.drawField(dc, cx, label(:hr), botLabelY, hrText,
            [botTop, botBottom], DrawUtil.widthAt(dc, botBottom) - Layout.scale(w, 8), text, text);

        // While stopped, the built-in profiles keep the TIMER label and show
        // the red ring around the display instead.
        if (m.state == STATE_PAUSED) {
            DrawUtil.drawStopRing(dc);
        } else if (m.state == STATE_RECORDING && DrawUtil.before(m.startRingUntil)) {
            // Green ring for 2 s after starting or resuming
            DrawUtil.drawRing(dc, 0x00FF00);
        }
    }

    // ------------------------------------------------------------------
    // Lap banner
    // ------------------------------------------------------------------

    //! Like the built-in lap banner (black whatever the
    //! background setting): the lap number in grey (digits on rows 20-68),
    //! the lap time large (rows 92-159) and the total time below it (rows
    //! 185-238), both with superscript hundredths, no labels or lines.
    private function drawLapAlert(dc as Graphics.Dc, m as ActivityModel) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var numTop = Layout.scale(h, 20);
        var numBottom = Layout.scale(h, 69);
        var number = m.lapAlertNumber.format("%d");
        var font = DrawUtil.fitFont(dc, number, Layout.room(w, numTop, numBottom, w), numBottom - numTop);
        dc.setColor(Theme.ink(COLOR_LAP_NUMBER, Graphics.COLOR_WHITE), Graphics.COLOR_TRANSPARENT);
        dc.drawText(Layout.cx(w, numTop, numBottom, cx), (numTop + numBottom) / 2, font, number,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var lapBand = [Layout.scale(h, 92), Layout.scale(h, 160)];
        DrawUtil.drawTimerValue(dc, m.lapAlertTimeMs, true, Layout.cx(w, lapBand[0], lapBand[1], cx), lapBand,
            Layout.room(w, lapBand[0], lapBand[1], DrawUtil.widthAt(dc, lapBand[0]) - Layout.scale(w, 24)),
            Graphics.COLOR_WHITE);
        var totalBand = [Layout.scale(h, 185), Layout.scale(h, 239)];
        DrawUtil.drawTimerValue(dc, m.lapAlertTotalMs, true, cx, totalBand,
            DrawUtil.widthAt(dc, (totalBand[0] + totalBand[1]) / 2) - Layout.scale(w, 24), Graphics.COLOR_WHITE);
    }
}
