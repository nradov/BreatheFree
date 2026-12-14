import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! On-watch settings ("Options"), opened before the activity starts with
//! UP or hold MENU, or by swiping right on touch watches without an UP
//! button. The same settings are also editable from the Connect IQ phone
//! app.
module SettingsMenu {
    function show() as Void {
        var menu = new WatchUi.Menu2({ :title => WatchUi.loadResource(Rez.Strings.SettingsTitle) as String });
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.SettingActivityType) as String,
            $.activityTypeName($.getModel().activityType),
            :activityType,
            null));
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.SettingBackground) as String,
            backgroundName($.Theme.readBackground()),
            :backgroundColor,
            null));
        WatchUi.pushView(menu, new SettingsMenuDelegate(), WatchUi.SLIDE_UP);
    }

    //! "White", "Black", or for the default "Default (White)" / "Default
    //! (Black)" depending on the display.
    function backgroundName(choice as Number) as String {
        if (choice == $.BACKGROUND_WHITE) {
            return WatchUi.loadResource(Rez.Strings.BackgroundWhite) as String;
        } else if (choice == $.BACKGROUND_BLACK) {
            return WatchUi.loadResource(Rez.Strings.BackgroundBlack) as String;
        }
        var actual = WatchUi.loadResource($.Theme.amoled ? Rez.Strings.BackgroundBlack : Rez.Strings.BackgroundWhite) as String;
        return (WatchUi.loadResource(Rez.Strings.BackgroundDefault) as String) + " (" + actual + ")";
    }
}

class SettingsMenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        if (item.getId() == :activityType) {
            var current = getModel().activityType;
            var menu = new WatchUi.Menu2({
                :title => WatchUi.loadResource(Rez.Strings.SettingActivityType) as String,
                :focus => current
            });
            menu.addItem(new WatchUi.MenuItem(activityTypeName(TYPE_BREATHWORK), null, TYPE_BREATHWORK, null));
            menu.addItem(new WatchUi.MenuItem(activityTypeName(TYPE_STRENGTH), null, TYPE_STRENGTH, null));
            menu.addItem(new WatchUi.MenuItem(activityTypeName(TYPE_MEDITATION), null, TYPE_MEDITATION, null));
            WatchUi.pushView(menu, new ActivityTypeMenuDelegate(item), WatchUi.SLIDE_LEFT);
        } else if (item.getId() == :backgroundColor) {
            var menu = new WatchUi.Menu2({
                :title => WatchUi.loadResource(Rez.Strings.SettingBackground) as String,
                :focus => Theme.readBackground()
            });
            menu.addItem(new WatchUi.MenuItem(SettingsMenu.backgroundName(BACKGROUND_DEFAULT), null, BACKGROUND_DEFAULT, null));
            menu.addItem(new WatchUi.MenuItem(SettingsMenu.backgroundName(BACKGROUND_WHITE), null, BACKGROUND_WHITE, null));
            menu.addItem(new WatchUi.MenuItem(SettingsMenu.backgroundName(BACKGROUND_BLACK), null, BACKGROUND_BLACK, null));
            WatchUi.pushView(menu, new BackgroundMenuDelegate(item), WatchUi.SLIDE_LEFT);
        }
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

class ActivityTypeMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _parentItem as WatchUi.MenuItem;

    function initialize(parentItem as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _parentItem = parentItem;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var type = item.getId() as Number;
        getModel().setActivityType(type);
        _parentItem.setSubLabel(activityTypeName(type));
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class BackgroundMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _parentItem as WatchUi.MenuItem;

    function initialize(parentItem as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _parentItem = parentItem;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var choice = item.getId() as Number;
        Application.Properties.setValue("backgroundColor", choice);
        Theme.refresh();
        _parentItem.setSubLabel(SettingsMenu.backgroundName(choice));
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
