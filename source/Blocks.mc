import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Texts of the page, loaded once.
module Str {
    var ready as Boolean = false;
    var noSens as String = "";
    var noVisible as String = "";
    var radar as String = "";
    var di2 as String = "";

    function s(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    function load() as Void {
        if (ready) {
            return;
        }
        noSens = s(Rez.Strings.noSens);
        noVisible = s(Rez.Strings.noVisible);
        radar = s(Rez.Strings.nRad);
        di2 = s(Rez.Strings.nDi2);
        ready = true;
    }
}

//! Field colours in daylight and at night. The background colours also match tools/icons.sh.
module Col {
    const BG = 0xF7F7F7;
    const TRACK = 0xD6D6D6;         // the arc with no battery level on it
    const GOOD = 0x1DB97A;          // battery: normal
    const LOW = 0xF5A623;           // low
    const CRIT = 0xE53935;          // critical
    const TXT = 0x313131;           // figures
    const SUB = 0x5A5A5A;           // the power-average label and the sensor names
    const OFF_TRACK = 0xE6E6E6;     // a block without connection is dimmed as a whole
    const DARK_BG = 0x101819;       // the native Edge 850 field's colour in dark mode
    const DARK_TRACK = 0x59656B;
    const DARK_OFF_TRACK = 0x343D40;
    const DARK_TXT = 0xF7F7F7;
    const DARK_SUB = 0xBAC4C9;

    //! Battery percentage: green normally, amber when low (20 % or less), red when critical (10 % or less).
    function pct(p as Number) as Number {
        return (p <= 10) ? CRIT : ((p <= 20) ? LOW : GOOD);
    }

    //! Battery state as the sensor reports it: new, good and OK are normal.
    function state(st as Number) as Number {
        return (st >= 5) ? CRIT : ((st == 4) ? LOW : GOOD);
    }
}

//! What one block shows. Filled from the model before each draw; the view adds where it is.
//!
//! The battery arc shows a measured level or a visual approximation for an ANT+ state.
//! A disconnected sensor has a dimmed track and icon, with the reading area blank.
class Block {
    var type as Number = 0;
    var on as Boolean = false;      // connected: the block is live and takes taps
    var x0 as Number = 0;           // the block's touch area: its cell, x0 <= x < x1, y0 <= y < y1
    var x1 as Number = 0;
    var y0 as Number = 0;
    var y1 as Number = 0;

    var big as String = "";         // the figure: "250", "Z4", "—"; empty when `note` goes instead
    var sep as String = "";         // between the two figures of a gear: "×"
    var big2 as String = "";        // the second one (sprocket teeth)
    var icon as Number = -1;        // icon before the reading (Pics), -1 when there is none
    var tag as String = "";         // small, after the figure: "3 s", "10 s"
    var note as String = "";        // instead of a figure: "Radar", "Di2"

    var arc as Number = 0;          // plain track, measured fill, ANT+ state fill or hidden
    var pct as Number = 0;          // portion of the arc to draw (not necessarily a measured percentage)
    var color as Number = 0;        // of the fill
    var drewNote as Boolean = false; // whether the name fit, for the log
}

module Blk {
    const DASH = "—";
    const TRACK = 0;
    const FILL = 1;
    const STATE = 2;
    const NO_ARC = 3;
    const STATE_FILL = [100, 80, 60, 20, 10] as Array<Number>;

    function fill(b as Block, m as Model, t as Number) as Void {
        var s = m.slots[t];
        var mode = Cfg.mode(t);
        b.type = t;
        b.on = s.conn;
        b.big = "";
        b.sep = "";
        b.big2 = "";
        b.icon = -1;
        b.tag = "";
        b.note = "";
        b.arc = (mode & DisplayMode.BATTERY) != 0 ? TRACK : NO_ARC;
        b.pct = 0;
        b.color = Col.TRACK;
        if (!s.conn) {
            // Without connection: a dimmed icon and, if enabled, a plain grey arc.
            return;
        }
        if (b.arc == TRACK) {
            if (s.pct >= 0) {
                b.arc = FILL;
                b.pct = s.pct;
                b.color = Col.pct(s.pct);
            } else if (s.st > 0) {
                b.arc = STATE;
                b.pct = STATE_FILL[s.st - 1];
                b.color = Col.state(s.st);
            }
        }
        if ((mode & DisplayMode.READING) == 0) {
            if (mode == DisplayMode.BATTERY_AND_NAME) {
                b.note = t == Sn.RAD ? Str.radar : Str.di2;
            }
            return;
        }
        var a = s.a;
        var c = s.b;
        if (t == Sn.PWR) {
            // 0 W is a reading; only a missing one is a dash.
            var p = m.powerAvg(m.pSecs);
            b.big = (p != null) ? p.toString() : DASH;
            b.icon = Pics.POWER_ICON;
            if (m.pSecs > 1) {
                b.tag = m.pSecs.toString() + " s";
            }
        } else if (t == Sn.HR) {
            b.big = DASH;
            b.icon = Pics.HR_ICON;
            if (m.hrZone) {
                var z = (a != null) ? m.zone(a) : null;
                if (z != null) {
                    b.big = "Z" + z.toString();
                }
            } else if (a != null) {
                b.big = a.toString();
            }
        } else if (t == Sn.RAD) {
            // Vehicles behind, including zero, or the radar's name when there is no reading.
            if (a != null) {
                b.big = a.toString();
                b.icon = Pics.RADAR_ICON;
            } else {
                b.note = Str.radar;
            }
        } else {
            // The gear, chainring × sprocket, when the Edge knows the teeth of both; else its name.
            if (a != null && c != null) {
                b.big = a.toString();
                b.sep = "×";
                b.big2 = c.toString();
                b.icon = Pics.DI2_ICON;
            } else {
                b.note = Str.di2;
            }
        }
    }
}
