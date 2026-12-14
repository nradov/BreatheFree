import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;

// Values of the "backgroundColor" setting.
const BACKGROUND_DEFAULT = 0;  // white on memory-in-pixel screens, black on AMOLED
const BACKGROUND_WHITE = 1;
const BACKGROUND_BLACK = 2;

//! Colours that depend on the device and on the Background Color setting.
//!
//! - Data screens (and the lap banner) follow the Background Color
//!   setting, like the built-in activity profiles. Its default is white on
//!   memory-in-pixel (MIP) displays and black on AMOLED displays, where
//!   large white areas cost battery and Garmin's own activities are dark.
//! - Menus and summary detail screens follow the display type: white
//!   lists on MIP, as on the built-in screens, and black lists on AMOLED.
module Theme {
    var amoled as Boolean = false;
    var dataDark as Boolean = false;
    var mono as Boolean = false;
    // Device facts read once (System.getDeviceSettings() builds a new
    // object on every call, and drawing asks for these many times a frame)
    var round as Boolean = true;          // round screen
    var notRectangle as Boolean = true;   // round or semi-octagonal
    var screenHeight as Number = 0;
    var upButton as Boolean = true;

    //! Re-read the device and the setting (at start-up and whenever the
    //! setting changes).
    function refresh() as Void {
        var settings = System.getDeviceSettings();
        // AMOLED displays are the ones that need burn-in protection. (It
        // has been reported true on a non-AMOLED fēnix 5X beta firmware,
        // since fixed; the Background Color setting overrides it anyway:
        // https://forums.garmin.com/developer/connect-iq/i/bug-reports/requiresburninprotection-returns-true-on-fenix-5x-14-72-beta )
        amoled = (settings has :requiresBurnInProtection) && settings.requiresBurnInProtection;
        mono = (System has :SCREEN_SHAPE_SEMI_OCTAGON)
            && settings.screenShape == System.SCREEN_SHAPE_SEMI_OCTAGON;
        round = settings.screenShape == System.SCREEN_SHAPE_ROUND;
        notRectangle = settings.screenShape != System.SCREEN_SHAPE_RECTANGLE;
        screenHeight = settings.screenHeight;
        upButton = !(settings has :inputButtons) || (settings.inputButtons & System.BUTTON_INPUT_UP) != 0;
        var choice = readBackground();
        dataDark = choice == BACKGROUND_BLACK || (choice == BACKGROUND_DEFAULT && amoled);
    }

    function readBackground() as Number {
        try {
            var value = Application.Properties.getValue("backgroundColor");
            if (value == BACKGROUND_WHITE || value == BACKGROUND_BLACK) {
                return value as Number;
            }
        } catch (e) {
            // Missing or unreadable setting: the default below
        }
        return BACKGROUND_DEFAULT;
    }

    //! Whether the device has an UP button. Touch watches without one
    //! (Venu, vivoactive) reach activity options by swiping instead.
    //! Known issue: a Venu 2S reported UP/DOWN on the device (correct in
    //! the simulator); holding MENU still opens options there:
    //! https://forums.garmin.com/developer/connect-iq/i/bug-reports/devicesettings-inputbuttons-incorrect-on-venu2s-device
    function hasUpButton() as Boolean {
        return upButton;
    }

    //! Black-and-white displays. Connect IQ doesn't report the number of
    //! display colours, so this goes by the screen shape: the
    //! semi-octagonal screens (Instinct 2 / 3 Solar / E) are all
    //! black-and-white memory-in-pixel displays (semi-octagon as an
    //! Instinct indicator, as suggested on the Connect IQ forum:
    //! https://forums.garmin.com/developer/connect-iq/f/discussion/285608/targeting-the-instinct-2-series ).
    //! Colours there map to black
    //! or white, so accents (orange lines, green battery, red ring...) use
    //! the text colour.
    function isMono() as Boolean {
        return mono;
    }

    //! color on colour displays, monoColor on black-and-white ones.
    function ink(color as Number, monoColor as Number) as Number {
        return isMono() ? monoColor : color;
    }

    // Data screens
    function dataBg() as Number {
        return dataDark ? Graphics.COLOR_BLACK : Graphics.COLOR_WHITE;
    }

    function dataText() as Number {
        return dataDark ? Graphics.COLOR_WHITE : Graphics.COLOR_BLACK;
    }

    // Menus and summary detail screens
    function uiBg() as Number {
        return amoled ? Graphics.COLOR_BLACK : Graphics.COLOR_WHITE;
    }

    function uiText() as Number {
        return amoled ? Graphics.COLOR_WHITE : Graphics.COLOR_BLACK;
    }

    //! Unselected menu items (built-in MIP: #555555).
    function uiSubtle() as Number {
        return amoled ? Graphics.COLOR_LT_GRAY : 0x555555;
    }

    //! Summary menu panel. On AMOLED a dark grey panel keeps it distinct
    //! from the black summary page behind it.
    function uiPanel() as Number {
        return amoled ? 0x222222 : Graphics.COLOR_WHITE;
    }
}
