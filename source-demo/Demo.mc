import Toybox.Activity;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Demo build only (demo.jungle). The simulator has no ANT+ or Bluetooth sensors, so here they
//! are scripted, by DEMO_SCENARIO (tools/demo.sh <scenario>):
//!   0  the real source (EdgeSource) with nothing scripted: what the release build does in the simulator
//!   1  the four sensors connected: power meter 85 %, radar 70 % with 2 vehicles behind, shifting
//!      on 50 × 17 with battery unknown, strap 62 %
//!   2  a whole life, from a clean start, one event every few seconds (see DemoSource.life)
//!   3  the field opened again after scenario 2: nothing connected, what storage remembers dimmed;
//!      the strap comes back after 12 s
//!   4  scenario 1 with taps scripted on the four blocks: power to 3 s and 10 s, heart rate to zone,
//!      power back to instantaneous, heart rate back to bpm; radar and shifting, left to the Edge
//!   5  scenario 1 without scripted taps: tap the simulator's screen yourself (tools/sim-tap.sh)
//!   6  states: power critical (8 %) with no reading yet, radar that only says "low" and sees no
//!      vehicle, shifting that only says "good" and gives no gear, strap disconnected
//!   7  one block (strap)       8  two blocks (power, strap)       9  three (power, radar, strap)
//!  10  nothing connected, the four remembered and dimmed, with different batteries in storage
//!  11  scenario 2's script without clearing storage first
//!  12  scenario 1 with "vehicles and gear" off: radar and shifting show their names
//!  13  scenario 1 with a radar that gives no reading and a shifting that gives no teeth: their names
//!  14  a clean start with no sensor at all: the message
//!  15  the Edge's Music screen of the photo (IMG_6189): power meter not connected with its stored
//!      state ("good"), radar connected at 100 % with no reading, shifting not connected with no
//!      battery stored, no strap ever. Put it in "2 Fields B" (two half-width fields, like the
//!      Music screen) and in "1 Field B" (one full-width field)
//!  16  the four connected in a half-width field (209 x 118, two rows of two) with taps scripted
//!      on each cell: power, radar, shifting, strap, then the corners of power and strap
//!  17  connection, disconnection and reconnection, from a clean start:
//!        0 s the four connected       8 s the strap drops      14 s the power meter drops
//!       20 s the strap is back (battery unknown, its level 4 s later)      28 s the power meter is back
//! Every change of what the blocks show is logged, with the memory in use, and every tap
//! ("TAP x,y -> handled").
(:demo)
function makeView() as SensorPageView {
    return new DemoView();
}

(:demo)
class DemoSource extends Source {
    var sc as Number;
    var t as Number = 0;            // seconds since the start
    hidden var mSeed as Number = 4321;

    function initialize(scenario as Number) {
        Source.initialize();
        sc = scenario;
    }

    hidden function rnd(n as Number) as Number {
        mSeed = (mSeed * 1103515245 + 12345) & 0x7fffffff;
        return (mSeed >> 8) % n;
    }

    hidden function on(out as Array<Live>, type as Number, id as String, pct as Number, st as Number, a as Number?, b as Number?) as Void {
        var o = out[type];
        o.conn = true;
        o.id = id;
        o.pct = pct;
        o.st = st;
        o.a = a;
        o.b = b;
    }

    function poll(info as Activity.Info, now as Number, out as Array<Live>) as Void {
        t++;
        if (sc == 1 || sc == 4 || sc == 5 || sc == 12 || sc == 13 || sc == 16) {
            all(out);
        } else if (sc == 15) {
            on(out, Sn.RAD, "4321", 100, 0, null, null);
        } else if (sc == 17) {
            cycle(out);
        } else if (sc == 2 || sc == 11) {
            life(out);
        } else if (sc == 3) {
            if (t >= 12) {
                on(out, Sn.HR, "27455", (t >= 16) ? 60 : -1, 0, 131, null);
            }
        } else if (sc == 6) {
            on(out, Sn.PWR, "12345", 8, 0, null, null);
            on(out, Sn.RAD, "4321", -1, 4, 0, null);
            on(out, Sn.DI2, "8001", -1, 2, null, null);
        } else if (sc == 7) {
            on(out, Sn.HR, "27455", 62, 0, 148, null);
        } else if (sc == 8) {
            on(out, Sn.PWR, "12345", 85, 0, 251, null);
            on(out, Sn.HR, "27455", 62, 0, 148, null);
        } else if (sc == 9) {
            on(out, Sn.PWR, "12345", 85, 0, 251, null);
            on(out, Sn.RAD, "4321", 70, 0, 1, null);
            on(out, Sn.HR, "27455", 62, 0, 148, null);
        }
    }

    //! The four connected, with live looking numbers.
    hidden function all(out as Array<Live>) as Void {
        var p = (sc == 1 || sc == 12) ? 250 + rnd(9) - 4 : [212, 236, 251, 268, 240, 255, 231, 262][t % 8];
        on(out, Sn.PWR, "12345", 85, 0, p, null);
        on(out, Sn.RAD, "4321", 70, 0, (sc == 13) ? null : 2, null);
        on(out, Sn.DI2, "", -1, 0, (sc == 13) ? null : 50, 17);
        on(out, Sn.HR, "27455", 62, 0, (sc == 1 || sc == 12) ? 148 : 166 + rnd(5), null);
    }

    //! Scenario 17: connection, disconnection and reconnection, steady numbers.
    hidden function cycle(out as Array<Live>) as Void {
        if (t < 14 || t >= 28) {
            on(out, Sn.PWR, "12345", -1, 2, 230, null);
        }
        on(out, Sn.RAD, "4321", 70, 0, 1, null);
        on(out, Sn.DI2, "", -1, 0, 50, 17);
        if (t < 8) {
            on(out, Sn.HR, "27455", 62, 0, 142, null);
        } else if (t >= 20) {
            on(out, Sn.HR, "27455", (t >= 24) ? 61 : -1, 0, 142, null);
        }
    }

    //! A whole life, with steady numbers so the log only moves when something happens:
    //!    5 s  the strap connects (battery unknown)       9 s  its battery arrives: 62 %
    //!   12 s  the power meter connects                   14 s  ANT+ says its battery is "good"
    //!   18 s  Bluetooth gives its level: 85 %            20 s  the radar connects (battery unknown)
    //!   23 s  radar battery: "good"                      26 s  the shifting connects
    //!   30 s  radar level over Bluetooth: 70 %           34 s  0 W and no vehicles, for 6 s
    //!   42 s  the power meter drops                      52 s  it comes back (level 3 s later)
    //!   60 s  the radar drops                            68 s  another power meter (777) takes over
    //!   74 s  its level: 40 %                            80 s  the strap's battery falls to 9 %
    //!   86 s  everything drops
    hidden function life(out as Array<Live>) as Void {
        if (t >= 86) {
            return;
        }
        if (t >= 5) {
            on(out, Sn.HR, "27455", (t >= 80) ? 9 : ((t >= 9) ? 62 : -1), 0, 142, null);
        }
        if (t >= 12 && t < 42) {
            on(out, Sn.PWR, "12345", (t >= 18) ? 85 : -1, (t >= 14) ? 2 : 0, (t >= 34 && t < 40) ? 0 : 230, null);
        } else if (t >= 52 && t < 68) {
            on(out, Sn.PWR, "12345", (t >= 55) ? 84 : -1, 0, 230, null);
        } else if (t >= 68) {
            on(out, Sn.PWR, "777", (t >= 74) ? 40 : -1, 0, 198, null);
        }
        if (t >= 20 && t < 60) {
            on(out, Sn.RAD, "4321", (t >= 30) ? 70 : -1, (t >= 23) ? 2 : 0, (t >= 34 && t < 40) ? 0 : 1, null);
        }
        if (t >= 26) {
            on(out, Sn.DI2, "", -1, 0, 50, 17);
        }
    }
}

(:demo)
class DemoView extends SensorPageView {
    hidden var mSc as Number = 0;
    hidden var mT as Number = 0;
    hidden var mLast as String = "";

    function initialize() {
        mSc = DEMO_SCENARIO;
        // What storage holds when the field opens.
        if (mSc != 0 && mSc != 3 && mSc != 11) {
            Application.Storage.clearValues();
        }
        if (mSc == 6) {
            Application.Storage.setValue("h3", ["27455", 62, 0] as Array<Application.Storage.ValueType>);
        } else if (mSc == 15) {
            Application.Storage.setValue("h0", ["12345", -1, 2] as Array<Application.Storage.ValueType>);
            Application.Storage.setValue("h2", ["", -1, 0] as Array<Application.Storage.ValueType>);
        } else if (mSc == 10) {
            Application.Storage.setValue("h0", ["12345", 85, 0] as Array<Application.Storage.ValueType>);
            Application.Storage.setValue("h1", ["4321", -1, 2] as Array<Application.Storage.ValueType>);
            Application.Storage.setValue("h2", ["", -1, 0] as Array<Application.Storage.ValueType>);
            Application.Storage.setValue("h3", ["27455", 9, 0] as Array<Application.Storage.ValueType>);
        }
        SensorPageView.initialize((mSc == 0) ? new EdgeSource() : new DemoSource(mSc));
        if (mSc != 0) {
            Cfg.extra = mSc != 12;
        }
        System.println("DEMO scenario " + mSc.toString());
    }

    function compute(info as Activity.Info) as Void {
        SensorPageView.compute(info);
        mT++;
        if (mSc != 0) {
            // zones that put the demo's heart rate in zone 4
            model().zones = [95, 114, 133, 152, 171, 190] as Array<Number>;
        }
        if (mSc == 16) {
            // a half-width field: power and radar on top, shifting and strap below (104/105 x 59)
            if (mT == 8) {
                tap(52, 29);
            } else if (mT == 11) {
                tap(156, 29);
            } else if (mT == 14) {
                tap(52, 88);
            } else if (mT == 17) {
                tap(156, 88);
            } else if (mT == 20) {
                tap(103, 58);
            } else if (mT == 23) {
                tap(208, 117);
            }
        }
        if (mSc == 4) {
            // the four blocks are 105 px wide: power, radar, shifting, strap
            if (mT == 8 || mT == 14 || mT == 26) {
                tap(52, 60);
            } else if (mT == 20 || mT == 32) {
                tap(367, 60);
            } else if (mT == 38) {
                tap(157, 60);
            } else if (mT == 42) {
                tap(262, 60);
            }
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        SensorPageView.onUpdate(dc);
        var s = "";
        for (var i = 0; i < blockCount(); i++) {
            var b = blockAt(i);
            var txt = b.big + ((b.big2.length() > 0) ? " " + b.sep + " " + b.big2 : "");
            if (b.big.length() > 0 && (mSc == 1 || mSc == 4 || mSc == 5 || mSc == 12 || mSc == 13 || mSc == 16) && (b.type == Sn.PWR || b.type == Sn.HR) && b.big.find("Z") == null) {
                txt = "#";          // these numbers move every second: leave them out of the change log
            }
            s += " | T" + b.type.toString() + (b.on ? " ON " : " off ") + (b.icon >= 0 ? "(i) " : "") + txt + ((b.tag.length() > 0) ? " " + b.tag : "") + ((b.note.length() > 0) ? "[" + b.note + "]" : "");
            if (b.arc == Blk.NO_ARC) {
                s += " arc=hidden";
            } else if (b.arc == Blk.TRACK) {
                s += " arc=track";
            } else {
                s += " arc=" + (b.arc == Blk.STATE ? "approx " : "") + b.pct.toString() + "%";
            }
        }
        if (blockCount() == 0) {
            s = " | none";
        }
        s = dc.getWidth().toString() + "x" + dc.getHeight().toString() + " n=" + blockCount().toString() + s;
        if (!s.equals(mLast)) {
            mLast = s;
            var st = System.getSystemStats();
            System.println("t=" + mT.toString() + " " + s + " saves=" + model().saves.toString() + " mem=" + st.usedMemory.toString() + "/" + st.totalMemory.toString());
        }
    }

    function tap(x as Number, y as Number) as Boolean {
        var r = SensorPageView.tap(x, y);
        System.println("TAP " + x.toString() + "," + y.toString() + " -> " + (r ? "handled" : "left to the Edge") + " t=" + mT.toString() + " power=" + model().pSecs.toString() + "s hr=" + (model().hrZone ? "zone" : "bpm"));
        return r;
    }
}
