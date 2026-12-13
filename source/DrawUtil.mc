import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;

//! Drawing and formatting helpers shared by the views.
module DrawUtil {

    // Shown for a field with no value, as on the built-in data screens.
    const EMPTY = "-----";

    // Value fonts from largest to smallest. Number fonts only contain digits
    // and a few symbols, which is all the values use.
    const VALUE_FONTS = [
        Graphics.FONT_NUMBER_THAI_HOT,
        Graphics.FONT_NUMBER_HOT,
        Graphics.FONT_NUMBER_MEDIUM,
        Graphics.FONT_NUMBER_MILD,
        Graphics.FONT_LARGE,
        Graphics.FONT_MEDIUM,
        Graphics.FONT_SMALL,
        Graphics.FONT_TINY
    ];

    // System.getTimer() counts milliseconds since the watch booted in a
    // 32-bit signed integer, so it turns negative after about 24.8 days of
    // uptime. These helpers stay correct when that happens.

    //! (timer / periodMs) mod n, never negative. For blinking and rotating.
    function phase(periodMs as Number, n as Number) as Number {
        var p = (System.getTimer() / periodMs) % n;
        return p < 0 ? p + n : p;
    }

    //! True until a deadline computed as System.getTimer() + duration.
    function before(deadline as Number) as Boolean {
        return deadline - System.getTimer() > 0;
    }

    function isRound() as Boolean {
        return System.getDeviceSettings().screenShape != System.SCREEN_SHAPE_RECTANGLE;
    }

    //! Usable screen width at row y (the chord of the circle on round and
    //! semi-octagon screens).
    function widthAt(dc as Graphics.Dc, y as Number) as Number {
        var w = dc.getWidth();
        if (!isRound()) {
            return w;
        }
        var r = w / 2.0;
        var d = y - dc.getHeight() / 2.0;
        var sq = r * r - d * d;
        if (sq <= 0) {
            return 0;
        }
        return (2 * Math.sqrt(sq)).toNumber();
    }

    // Digits fill only part of a font's box, and how much differs between
    // watches: newer number fonts are padded above and below the digits
    // (e.g. 39 px digits in a font about 76 px tall), older ones
    // aren't (fēnix 5 Plus series). The padding shows up in the font
    // metrics: digits sit on the baseline with as much padding below them
    // (the descent) as above, so digit height = ascent - descent; with no
    // descent there is no padding and the digits are the ascent. Text
    // fonts have real descenders, so their digit (capital) height is
    // estimated as 62% of the font height (280 px reference screen: FONT_LARGE digits 25.6 px).
    //
    // Sources (forum posts, not Garmin documentation):
    // - padding around number-font digits on newer watches, none on the
    //   fēnix 5 / 935 / 945 generation:
    //   https://forums.garmin.com/developer/connect-iq/f/discussion/211610/font-height
    //   https://forums.garmin.com/developer/connect-iq/f/discussion/207742/heights-of-system-number-fonts-are-way-out
    // - "descent 0 -> digit height = ascent", and heights derived from
    //   ascent and descent otherwise:
    //   https://forums.garmin.com/developer/connect-iq/f/discussion/318635/function-returning-approx-true-height-for-build-in-number-fonts
    // Garmin's device reference names fonts by digit size (e.g. Descent
    // Mk3 43mm FONT_NUMBER_MEDIUM: height 100, ..._NUMBER_51):
    //   https://developer.garmin.com/connect-iq/device-reference/descentmk343mm
    const TEXT_DIGIT_RATIO = 0.62;

    // A font may exceed the built-in digit height by at most 3%. The system
    // fonts come in coarse steps (280 px reference screen: about 32, 40, 54 and 62 px
    // digits), so a Cardio size between two steps gets the smaller one:
    // values never look bigger than on the built-in screen, and the larger
    // top / bottom values stay larger than the middle ones.
    const FIT_TOLERANCE = 1.03;

    function isNumberFont(font as Graphics.FontDefinition) as Boolean {
        return font == Graphics.FONT_NUMBER_THAI_HOT || font == Graphics.FONT_NUMBER_HOT
            || font == Graphics.FONT_NUMBER_MEDIUM || font == Graphics.FONT_NUMBER_MILD;
    }

    //! Estimated height in pixels of a digit drawn in font, from the
    //! font metrics the watch reports.
    function digitHeight(dc as Graphics.Dc, font as Graphics.FontDefinition) as Number {
        var height = dc.getFontHeight(font);
        if (isNumberFont(font)) {
            var ascent = Graphics.getFontAscent(font);
            var descent = Graphics.getFontDescent(font);
            var digits = descent <= 0 ? ascent : ascent - descent;
            // Guard against unexpected metrics
            if (digits > height / 4 && digits <= height) {
                return digits;
            }
            return (height * 0.6).toNumber();
        }
        return (height * TEXT_DIGIT_RATIO + 0.5).toNumber();
    }

    //! Largest value font whose digits are at most digitH tall (positions
    //! in the code are measured digit rows from the built-in screens) and
    //! whose text fits maxW.
    function fitFont(dc as Graphics.Dc, text as String, maxW as Number, digitH as Number) as Graphics.FontDefinition {
        for (var i = 0; i < VALUE_FONTS.size(); i++) {
            var font = VALUE_FONTS[i] as Graphics.FontDefinition;
            if (digitHeight(dc, font) <= digitH * FIT_TOLERANCE && dc.getTextWidthInPixels(text, font) <= maxW) {
                return font;
            }
        }
        return Graphics.FONT_XTINY;
    }

    //! The preferred text font, or the next smaller one that fits maxW, so
    //! labels don't overflow on watches with smaller screens or larger
    //! fonts than the 280 px reference screen.
    function fitTextFont(dc as Graphics.Dc, text as String, maxW as Number,
            preferred as Graphics.FontDefinition) as Graphics.FontDefinition {
        var fonts = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL,
            Graphics.FONT_TINY, Graphics.FONT_XTINY];
        var started = false;
        for (var i = 0; i < fonts.size(); i++) {
            var f = fonts[i] as Graphics.FontDefinition;
            if (f == preferred) {
                started = true;
            }
            if (started && dc.getTextWidthInPixels(text, f) <= maxW) {
                return f;
            }
        }
        return Graphics.FONT_XTINY;
    }

    //! One data field in the style of the built-in data screens: a small
    //! label and a large value centered in a band.
    //! band is [top, bottom] of the value area. (Monkey C allows at most
    //! 9 parameters per method, so the band is passed as one array.)
    function drawField(dc as Graphics.Dc, cx as Number, label as String, labelY as Number,
            value as String, band as Array<Number>, maxW as Number,
            labelColor as Graphics.ColorType, valueColor as Graphics.ColorType) as Void {
        var top = band[0];
        var bottom = band[1];
        dc.setColor(labelColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, labelY, Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        if (value.length() == 0) {
            return;
        }
        var font = fitFont(dc, value, maxW, bottom - top);
        dc.setColor(valueColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (top + bottom) / 2, font, value, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //! Timer value like the built-in Timer field: "0:16" with the
    //! hundredths as a superscript when showHundredths is true and the
    //! time is under an hour. band is the measured digit rows of the main
    //! digits. Built-in: superscript digits about 45% of the
    //! main digit height (36 -> 16 px, 54 -> 25 px), never taller than
    //! 25 px on a 280 px screen, top-aligned with the main digits, after a
    //! gap of about 17% of the digit height.
    function drawTimerValue(dc as Graphics.Dc, ms as Number, showHundredths as Boolean, cx as Number,
            band as Array<Number>, maxW as Number, color as Graphics.ColorType) as Void {
        var main = formatDuration(ms);
        var sup = (showHundredths && ms < 3600000) ? ((ms % 1000) / 10).format("%02d") : "";
        var top = band[0];
        var bandH = band[1] - top;
        var supCap = Layout.scale(dc.getHeight(), 25);

        // Largest main font that fits with its superscript
        var font = Graphics.FONT_XTINY;
        var supFont = Graphics.FONT_XTINY;
        var gap = 0;
        for (var i = 0; i < VALUE_FONTS.size(); i++) {
            var f = VALUE_FONTS[i] as Graphics.FontDefinition;
            var d = digitHeight(dc, f);
            if (d > bandH * FIT_TOLERANCE) {
                continue;
            }
            // Sized from the band (the built-in digit size), not from the
            // font chosen, which may be smaller when no system font matches.
            var target = (bandH * 0.45).toNumber();
            if (target > supCap) {
                target = supCap;
            }
            var sf = superscriptFont(dc, target);
            var g = sup.length() > 0 ? (d * 0.17).toNumber() : 0;
            var total = dc.getTextWidthInPixels(main, f);
            if (sup.length() > 0) {
                total += g + dc.getTextWidthInPixels(sup, sf);
            }
            if (total <= maxW) {
                font = f;
                supFont = sf;
                gap = g;
                break;
            }
        }

        var mainW = dc.getTextWidthInPixels(main, font);
        var supW = sup.length() > 0 ? gap + dc.getTextWidthInPixels(sup, supFont) : 0;
        var left = cx - (mainW + supW) / 2;
        var cy = top + bandH / 2;
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left, cy, font, main, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        if (sup.length() > 0) {
            // Top-align the superscript digits with the main digits
            var digitTop = cy - digitHeight(dc, font) / 2;
            dc.drawText(left + mainW + gap, digitTop + digitHeight(dc, supFont) / 2, supFont, sup,
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    //! Largest text font whose digits are at most digitH tall.
    function superscriptFont(dc as Graphics.Dc, digitH as Number) as Graphics.FontDefinition {
        var fonts = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY];
        for (var i = 0; i < fonts.size(); i++) {
            var f = fonts[i] as Graphics.FontDefinition;
            if (digitHeight(dc, f) <= digitH * 1.1) {
                return f;
            }
        }
        return Graphics.FONT_XTINY;
    }

    //! Red ring around the display shown while the timer is stopped
    //! (built-in: 6 px of #F80000 on a 280 px screen).
    function drawStopRing(dc as Graphics.Dc) as Void {
        drawRing(dc, 0xF80000);
    }

    //! Ring around a round display, a border on other shapes (the
    //! semi-octagonal Instinct, rectangular Venu Sq). Black-and-white
    //! displays draw it in the data-screen text colour.

    //! 6 px (on a 280 px screen) ring around the edge of the display. The
    //! built-in profiles use red while stopped and green (#00FF00) for a
    //! couple of seconds after starting.
    function drawRing(dc as Graphics.Dc, color as Number) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var pen = Layout.scale(w, 6);
        if (pen < 2) {
            pen = 2;
        }
        dc.setColor(Theme.ink(color, Theme.dataText()), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(pen);
        if (System.getDeviceSettings().screenShape == System.SCREEN_SHAPE_ROUND) {
            dc.drawCircle(w / 2, h / 2, w / 2 - pen / 2);
        } else {
            dc.drawRectangle(pen / 2, pen / 2, w - pen, h - pen);
        }
        dc.setPenWidth(1);
    }

    function drawHeart(dc as Graphics.Dc, cx as Number, cy as Number, size as Number, color as Graphics.ColorType) as Void {
        var r = size / 4;
        if (r < 2) {
            r = 2;
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx - r, cy - r / 2, r);
        dc.fillCircle(cx + r, cy - r / 2, r);
        dc.fillPolygon([[cx - 2 * r, cy - r / 4], [cx + 2 * r, cy - r / 4], [cx, cy + 2 * r]]);
    }

    //! 1:05, 12:34 or 1:02:03
    function formatDuration(ms as Number) as String {
        var total = ms / 1000;
        var h = total / 3600;
        var m = (total / 60) % 60;
        var s = total % 60;
        if (h > 0) {
            return h.format("%d") + ":" + m.format("%02d") + ":" + s.format("%02d");
        }
        return m.format("%d") + ":" + s.format("%02d");
    }

    //! Summary time like the built-in summary: "0:01.7" (tenths) under an
    //! hour, "1:02:03" above.
    function formatDurationTenths(ms as Number) as String {
        if (ms >= 3600000) {
            return formatDuration(ms);
        }
        var total = ms / 1000;
        return (total / 60).format("%d") + ":" + (total % 60).format("%02d") + "." + ((ms % 1000) / 100).format("%d");
    }

    //! A respiration rate as reported by the watch
    //! (ActivityMonitor.Info.respirationRate is a whole number): no decimals.
    function formatRateWhole(rate as Float or Null) as String {
        if (rate == null) {
            return EMPTY;
        }
        return (rate + 0.5).toNumber().format("%d");
    }

    //! An averaged respiration rate, which can fall between whole numbers:
    //! one decimal.
    function formatRate(rate as Float or Null) as String {
        if (rate == null) {
            return EMPTY;
        }
        return rate.format("%.1f");
    }

    function formatNumber(value as Number or Null) as String {
        return value == null ? EMPTY : value.format("%d");
    }
}
