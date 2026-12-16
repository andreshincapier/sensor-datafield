import Toybox.Lang;
import Toybox.System;

//! One line per event that matters (a sensor connecting or dropping, a battery reading, a
//! Bluetooth step), with the seconds since the field started. On the Edge they end up in
//! GARMIN/Apps/LOGS/<name of the .prg>.TXT, if you create that file first.
module Log {
    var t0 as Number = 0;
    var on as Boolean = true;
    var views as Number = 0;        // views made so far: each one names itself in its lines

    function start() as Void {
        t0 = System.getTimer();
    }

    var keep as Array<String>?;     // the tests catch the lines here

    function p(msg as String) as Void {
        if (on) {
            System.println("[" + ((System.getTimer() - t0) / 1000).toString() + "] " + msg);
        }
        var k = keep;
        if (k != null && k.size() < 200) {
            k.add(msg);
        }
    }
}
