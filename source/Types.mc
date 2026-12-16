import Toybox.Activity;
import Toybox.Lang;

//! The four sensor types, in the order their blocks are drawn.
module Sn {
    const PWR = 0;      // power meter
    const RAD = 1;      // rear radar (ANT+)
    const DI2 = 2;      // electronic shifting
    const HR = 3;       // heart rate strap
    const N = 4;
}

//! What a source knows about one sensor type right now.
class Live {
    var conn as Boolean = false;    // really connected (not merely paired with the Edge)
    var id as String = "";          // which sensor it is; "" when that cannot be told
    var pct as Number = -1;         // battery percentage of that very sensor, -1 when unknown
    var st as Number = 0;           // battery state 1 new .. 5 critical when it gives no percentage, 0 unknown
    var a as Number?;               // reading: watts, vehicles behind, chainring teeth, beats per minute
    var b as Number?;               // reading: sprocket teeth

    function clear() as Void {
        conn = false;
        id = "";
        pct = -1;
        st = 0;
        a = null;
        b = null;
    }
}

//! Where the sensor states come from. The field uses EdgeSource; the demo build and the unit
//! tests use scripted ones, because the simulator has no ANT+ or Bluetooth sensors.
class Source {
    function initialize() {
    }

    //! Fill `out` (one cleared entry per sensor type) with the state at `now` (milliseconds).
    function poll(info as Activity.Info, now as Number, out as Array<Live>) as Void {
    }

    //! Once a second, after poll(): work of the source's own (the Bluetooth battery reader).
    //! The view calls it straight from compute(), so it starts high up the stack.
    function tick(now as Number) as Void {
    }

    //! The settings changed.
    function settingsChanged() as Void {
    }

    //! The field is closing.
    function stop() as Void {
    }
}
