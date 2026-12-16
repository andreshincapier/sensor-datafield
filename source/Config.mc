import Toybox.Application;
import Toybox.Lang;

module DisplayMode {
    const DEFAULT = -1;
    const HIDDEN = 0;
    const READING = 1;
    const BATTERY = 2;
    const BOTH = 3;
    const BATTERY_AND_NAME = 6;   // inherited from "Vehicles and gear" being off
}

//! User settings, read once and validated here. Edited from the on-device menu (which also works
//! on sideloaded installs) or from the Connect IQ app.
module Cfg {
    const DISPLAY_KEYS = ["showPower", "showRadar", "showDi2", "showPulse"] as Array<String>;

    var ble as Boolean = true;      // read the battery level of power meter, radar and strap over Bluetooth
    var di2 as Boolean = true;      // also that of the Di2, when stopped
    var extra as Boolean = true;    // legacy preference for vehicles and gears
    var display as Array<Number> = [DisplayMode.BOTH, DisplayMode.DEFAULT, DisplayMode.DEFAULT, DisplayMode.BOTH] as Array<Number>;
    var powerName as String = "";   // optional exact Bluetooth name of the power meter
    var di2Name as String = "";     // optional exact Bluetooth name of the Di2

    function flag(key as String, def as Boolean) as Boolean {
        var v = null;
        try {
            v = Application.Properties.getValue(key);
        } catch (e) {
        }
        if (v instanceof Lang.Boolean) {
            return v;
        }
        return def;
    }

    function load() as Void {
        ble = flag("ble", true);
        di2 = flag("di2", true);
        extra = flag("extra", true);
        powerName = name("powerName");
        di2Name = name("di2Name");
        for (var i = 0; i < DISPLAY_KEYS.size(); i++) {
            display[i] = DisplayMode.DEFAULT;
            try {
                var value = Application.Properties.getValue(DISPLAY_KEYS[i]);
                if (value instanceof Lang.Number && value >= DisplayMode.HIDDEN && value <= DisplayMode.BOTH) {
                    display[i] = value;
                }
            } catch (e) {
            }
        }
    }

    //! Preserve the old radar/Di2 presentation until the user chooses a mode for that sensor.
    function mode(sensor as Number) as Number {
        var selected = display[sensor];
        if (selected != DisplayMode.DEFAULT) {
            return selected;
        }
        return !extra && (sensor == Sn.RAD || sensor == Sn.DI2) ? DisplayMode.BATTERY_AND_NAME : DisplayMode.BOTH;
    }

    function name(key as String) as String {
        try {
            var v = Application.Properties.getValue(key);
            if (v instanceof Lang.String) {
                return v;
            }
        } catch (e) {
        }
        return "";
    }

    function set(key as String, value as Boolean or Number or String) as Void {
        try {
            Application.Properties.setValue(key, value);
        } catch (e) {
        }
        load();
    }
}
