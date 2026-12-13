import Toybox.Graphics;
import Toybox.Lang;

//! Screen-size independent layout.
//!
//! The built-in screens BreatheFree copies were measured on a 280 x 280
//! Descent Mk2, so positions and sizes in the code are written in that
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
}
