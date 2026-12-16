import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! The three top-level settings groups and actions on the Edge.
class SettingsMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => Str.s(Rez.Strings.AppName)});
        Cfg.load();
        addItem(new WatchUi.MenuItem(Str.s(Rez.Strings.sDisplay), null, "display", null));
        addItem(new WatchUi.MenuItem(Str.s(Rez.Strings.sBatteries), null, "batteries", null));
        addItem(new WatchUi.MenuItem(Str.s(Rez.Strings.sForget), null, "forget", null));
    }
}

module SettingsPages {
    const SENSOR_NAMES = [Rez.Strings.nPower, Rez.Strings.nRad, Rez.Strings.nDi2, Rez.Strings.nPulse] as Array<ResourceId>;
    const MODE_LABELS = [Rez.Strings.mHidden, Rez.Strings.mReading, Rez.Strings.mBattery, Rez.Strings.mBoth] as Array<ResourceId>;
    const MODE_CHOICES = [DisplayMode.BOTH, DisplayMode.READING, DisplayMode.BATTERY, DisplayMode.HIDDEN] as Array<Number>;

    function modeLabel(mode as Number) as String {
        return Str.s(mode == DisplayMode.BATTERY_AND_NAME ? Rez.Strings.mBatteryAndName : MODE_LABELS[mode]);
    }

    function visibility() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => Str.s(Rez.Strings.sDisplay)});
        for (var t = 0; t < Sn.N; t++) {
            menu.addItem(new WatchUi.MenuItem(Str.s(SENSOR_NAMES[t]), modeLabel(Cfg.mode(t)), t, null));
        }
        return menu;
    }

    function choices(title as String, current as Number) as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => title});
        for (var i = 0; i < MODE_CHOICES.size(); i++) {
            var mode = MODE_CHOICES[i];
            var selected = mode == current;
            menu.addItem(new WatchUi.MenuItem(modeLabel(mode), selected ? Str.s(Rez.Strings.vCurrent) : null, mode, null));
            if (selected) {
                menu.setFocus(i);
            }
        }
        return menu;
    }

    function batteries() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => Str.s(Rez.Strings.sBatteries)});
        menu.addItem(new WatchUi.ToggleMenuItem(Str.s(Rez.Strings.sBle), Str.s(Rez.Strings.vBleSensors), "ble", Cfg.ble, null));
        menu.addItem(new WatchUi.ToggleMenuItem(Str.s(Rez.Strings.sDi2), Str.s(Rez.Strings.vDi2), "di2", Cfg.di2, null));
        menu.addItem(new WatchUi.MenuItem(Str.s(Rez.Strings.sIdentification), null, "identification", null));
        return menu;
    }

    function identification() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => Str.s(Rez.Strings.sIdentification)});
        var automatic = Str.s(Rez.Strings.vAuto);
        menu.addItem(new WatchUi.MenuItem(Str.s(Rez.Strings.nPower), Cfg.powerName.length() > 0 ? Cfg.powerName : automatic, "powerName", null));
        menu.addItem(new WatchUi.MenuItem(Str.s(Rez.Strings.nDi2), Cfg.di2Name.length() > 0 ? Cfg.di2Name : automatic, "di2Name", null));
        return menu;
    }
}

class SettingsMenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        var app = Application.getApp() as SensorPageApp;
        if (id instanceof Lang.Number) {
            var choices = SettingsPages.choices(item.getLabel(), Cfg.mode(id));
            WatchUi.pushView(choices, new VisibilityDelegate(id, item), WatchUi.SLIDE_IMMEDIATE);
        } else if (item instanceof WatchUi.ToggleMenuItem) {
            Cfg.set(id as String, item.isEnabled());
            app.applySettings();
        } else if ("display".equals(id)) {
            WatchUi.pushView(SettingsPages.visibility(), self, WatchUi.SLIDE_IMMEDIATE);
        } else if ("batteries".equals(id)) {
            WatchUi.pushView(SettingsPages.batteries(), self, WatchUi.SLIDE_IMMEDIATE);
        } else if ("identification".equals(id)) {
            WatchUi.pushView(SettingsPages.identification(), self, WatchUi.SLIDE_IMMEDIATE);
        } else if ("forget".equals(id)) {
            var n = app.forget();
            item.setSubLabel(Str.s((n > 0) ? Rez.Strings.vForgot : Rez.Strings.vNone));
            WatchUi.requestUpdate();
        } else if (id instanceof Lang.String && (id.equals("di2Name") || id.equals("powerName"))) {
            var editor = new BleNameEditor(item, id);
            WatchUi.pushView(editor, new BleNameEditorDelegate(editor), WatchUi.SLIDE_IMMEDIATE);
        }
    }
}

class VisibilityDelegate extends WatchUi.Menu2InputDelegate {
    hidden var mSensor as Number;
    hidden var mSensorItem as WatchUi.MenuItem;

    function initialize(sensor as Number, item as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        mSensor = sensor;
        mSensorItem = item;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        Cfg.set(Cfg.DISPLAY_KEYS[mSensor], item.getId() as Number);
        mSensorItem.setSubLabel(SettingsPages.modeLabel(Cfg.mode(mSensor)));
        (Application.getApp() as SensorPageApp).applySettings();
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }
}
