import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

//! Screen-size independent layout.
//!
//! The built-in screens BreatheFree copies were measured on a 280 x 280
//! reference watch, so positions and sizes in the code are written in that
//! reference coordinate system and scaled to the actual screen at draw
//! time: horizontal values with the screen width, vertical values with the
//! screen height. Nothing assumes a particular screen size.
module Layout {
    //! Size of the reference screen the measurements were taken on.
    const REFERENCE = 280.0;

    //! A reference-screen value scaled to a screen dimension (width for
    //! x values, height for y values), rounded to the nearest pixel.
    function scale(size as Number, value as Float or Number) as Number {
        return (size * value / REFERENCE + 0.5).toNumber();
    }

    //! A line width or similar thickness: scaled, but never below 1 px.
    function thickness(size as Number, value as Float or Number) as Number {
        var t = scale(size, value);
        return t < 1 ? 1 : t;
    }

    // ------------------------------------------------------------------
    // Subscreen: the small round window in the top-right corner of the
    // Instinct 2 / 3 Solar / E. Content is kept out of it and the data
    // screens show heart rate in it, like the built-in activities.
    // WatchUi.getSubscreen() gives its bounding box (null without one);
    // usage from the Connect IQ forum:
    // https://forums.garmin.com/developer/connect-iq/f/discussion/285608/targeting-the-instinct-2-series
    // https://forums.garmin.com/developer/connect-iq/f/discussion/408254/instinct-2-sub-screen
    // ------------------------------------------------------------------

    var _sub as Array<Number> or Null = null;
    var _subRead as Boolean = false;

    //! [x, y, width, height] of the subscreen, or null if there is none.
    function subscreen() as Array<Number> or Null {
        if (!_subRead) {
            _subRead = true;
            if (WatchUi has :getSubscreen) {
                var box = WatchUi.getSubscreen();
                if (box != null) {
                    _sub = [box.x, box.y, box.width, box.height] as Array<Number>;
                }
            }
        }
        return _sub;
    }

    // Clearance around the subscreen (the lens bezel covers a few pixels
    // beyond its bounding box).
    const SUB_PAD = 6;

    //! First row below the subscreen (0 without one).
    function subBottom() as Number {
        var s = subscreen();
        return s == null ? 0 : s[1] + s[3] + SUB_PAD;
    }

    //! Horizontal [left, right] free of the subscreen for content spanning
    //! rows top to bottom.
    function span(w as Number, top as Number, bottom as Number) as Array<Number> {
        var s = subscreen();
        if (s != null && top < s[1] + s[3] + SUB_PAD && bottom > s[1]) {
            // Beside the subscreen; also keep inside the screen outline at
            // the row closest to the edge (the semi-octagon's corners are cut)
            var h = System.getDeviceSettings().screenHeight;
            var r = w / 2.0;
            var d = (top - h / 2.0).abs();
            var d2 = (bottom - h / 2.0).abs();
            if (d2 > d) {
                d = d2;
            }
            var left = 0;
            if (d < r) {
                left = (r - Math.sqrt(r * r - d * d)).toNumber();
            }
            return [left, s[0] - SUB_PAD] as Array<Number>;
        }
        return [0, w] as Array<Number>;
    }

    //! x for centered content on rows top to bottom: normal unless it would
    //! run into the subscreen, then the middle of the free space.
    function cx(w as Number, top as Number, bottom as Number, normal as Number) as Number {
        var sp = span(w, top, bottom);
        return sp[1] < w ? (sp[0] + sp[1]) / 2 : normal;
    }

    //! Width available on rows top to bottom (at most maxW).
    function room(w as Number, top as Number, bottom as Number, maxW as Number) as Number {
        var sp = span(w, top, bottom);
        var free = sp[1] - sp[0] - scale(w, 8);
        return free < maxW ? free : maxW;
    }
}
