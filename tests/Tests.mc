import Toybox.Activity;
import Toybox.AntPlus;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

//! Unit tests. Build with `-t` and run with `monkeydo <prg> <device> -t` (see tools/test.sh).
//! The sensors are scripted (FakeSource): the simulator has none.
(:test)
class FakeSource extends Source {
    var live as Array<Live>;

    function initialize() {
        Source.initialize();
        live = [new Live(), new Live(), new Live(), new Live()] as Array<Live>;
    }

    //! Sensor type `t` is connected: which one, its battery (-1 / 0 unknown) and its readings.
    function set(t as Number, id as String, pct as Number, st as Number, a as Number?, b as Number?) as Void {
        var l = live[t];
        l.conn = true;
        l.id = id;
        l.pct = pct;
        l.st = st;
        l.a = a;
        l.b = b;
    }

    function gone(t as Number) as Void {
        live[t].clear();
    }

    function poll(info as Activity.Info, now as Number, out as Array<Live>) as Void {
        for (var t = 0; t < Sn.N; t++) {
            var l = live[t];
            var o = out[t];
            o.conn = l.conn;
            o.id = l.id;
            o.pct = l.pct;
            o.st = l.st;
            o.a = l.a;
            o.b = l.b;
        }
    }
}

(:test)
class ThemeTestView extends SensorPageView {
    var background as Graphics.ColorType = Graphics.COLOR_WHITE;

    function initialize(src as Source) {
        SensorPageView.initialize(src);
    }

    function getBackgroundColor() as Graphics.ColorType {
        return background;
    }
}

(:test)
module T {
    function eq(logger as Test.Logger, name as String, actual as Object?, expected as Object?) as Boolean {
        var ok = (actual == null && expected == null) || (actual != null && actual.equals(expected));
        if (!ok) {
            logger.error(name + ": got " + actual + ", expected " + expected);
        }
        return ok;
    }

    var src as FakeSource?;

    //! A view over a new scripted source, with nothing remembered and the settings as installed.
    function fresh() as SensorPageView {
        Application.Storage.clearValues();
        return again();
    }

    //! The same, keeping what storage remembers: the field opened again.
    function again() as SensorPageView {
        var s = new FakeSource();
        src = s;
        var v = new SensorPageView(s);
        Cfg.ble = false;
        Cfg.di2 = false;
        defaultDisplay();
        return v;
    }

    //! The drawing tests should not depend on the simulator operator's saved visibility.
    function defaultDisplay() as Void {
        Cfg.extra = true;
        for (var t = 0; t < Sn.N; t++) {
            Cfg.display[t] = DisplayMode.DEFAULT;
        }
    }

    function fake() as FakeSource {
        return src as FakeSource;
    }

    //! Some line contains `part`.
    function seen(lines as Array<String>, part as String) as Boolean {
        for (var i = 0; i < lines.size(); i++) {
            if (lines[i].find(part) != null) {
                return true;
            }
        }
        return false;
    }

    //! One second: compute() and a draw in a field of w x h.
    function step(v as SensorPageView, w as Number, h as Number) as Void {
        v.compute(new Activity.Info());
        var bb = Graphics.createBufferedBitmap({:width => w, :height => h}).get() as Graphics.BufferedBitmap;
        v.onUpdate(bb.getDc());
    }

    //! The block of a sensor type in the last draw, null when it has none.
    function block(v as SensorPageView, type as Number) as Block? {
        for (var i = 0; i < v.blockCount(); i++) {
            if (v.blockAt(i).type == type) {
                return v.blockAt(i);
            }
        }
        return null;
    }

    function all(f as FakeSource) as Void {
        f.set(Sn.PWR, "12345", 85, 0, 250, null);
        f.set(Sn.RAD, "4321", 70, 0, 2, null);
        f.set(Sn.DI2, "", -1, 0, 50, 17);
        f.set(Sn.HR, "27455", 62, 0, 148, null);
    }

    // For testStackRoom: what the calls below work on, kept here so that they carry nothing else.
    var bb as Graphics.BufferedBitmap?;
    var info as Activity.Info?;

    function canvas(w as Number, h as Number) as Void {
        bb = Graphics.createBufferedBitmap({:width => w, :height => h}).get() as Graphics.BufferedBitmap;
    }

    //! A draw, `n` calls further down the stack.
    function deepDraw(v as SensorPageView, n as Number) as Void {
        if (n > 0) {
            deepDraw(v, n - 1);
        } else {
            v.onUpdate((bb as Graphics.BufferedBitmap).getDc());
        }
    }

    //! A second of compute(), `n` calls further down the stack.
    function deepCompute(v as SensorPageView, n as Number) as Void {
        if (n > 0) {
            deepCompute(v, n - 1);
        } else {
            v.compute(info as Activity.Info);
        }
    }
}

// --- which blocks there are ------------------------------------------------------------------

(:test)
function testNoSensorNoBlock(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    T.step(v, 420, 198);
    var ok = T.eq(logger, "blocks", v.blockCount(), 0);
    for (var t = 0; t < Sn.N; t++) {
        ok = T.eq(logger, "shown " + t, v.model().shown(t), false) && ok;
    }
    return ok;
}

(:test)
function testBlocksFollowSensors(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    var ok = true;
    // one, two, three, four: always in the order power, radar, shifting, strap
    f.set(Sn.HR, "27455", 62, 0, 148, null);
    T.step(v, 420, 198);
    ok = T.eq(logger, "one", v.blockCount(), 1) && ok;
    ok = T.eq(logger, "one is the strap", v.blockAt(0).type, Sn.HR) && ok;
    ok = T.eq(logger, "one takes the width", v.blockAt(0).x1 - v.blockAt(0).x0, 420) && ok;
    f.set(Sn.PWR, "12345", 85, 0, 250, null);
    T.step(v, 420, 198);
    ok = T.eq(logger, "two", v.blockCount(), 2) && ok;
    ok = T.eq(logger, "power first", v.blockAt(0).type, Sn.PWR) && ok;
    ok = T.eq(logger, "strap second", v.blockAt(1).type, Sn.HR) && ok;
    ok = T.eq(logger, "half the width", v.blockAt(1).x0, 210) && ok;
    f.set(Sn.DI2, "", -1, 0, 50, 17);
    T.step(v, 420, 198);
    ok = T.eq(logger, "three", v.blockCount(), 3) && ok;
    ok = T.eq(logger, "shifting in the middle", v.blockAt(1).type, Sn.DI2) && ok;
    f.set(Sn.RAD, "4321", 70, 0, 2, null);
    T.step(v, 420, 198);
    ok = T.eq(logger, "four", v.blockCount(), 4) && ok;
    for (var t = 0; t < Sn.N; t++) {
        ok = T.eq(logger, "order " + t, v.blockAt(t).type, t) && ok;
        ok = T.eq(logger, "column " + t, v.blockAt(t).x0, t * 105) && ok;
    }
    return ok;
}

(:test)
function testGoneTurnsGreyAndComesBack(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    var ok = true;
    f.set(Sn.HR, "27455", 62, 0, 148, null);
    T.step(v, 420, 198);
    var b = T.block(v, Sn.HR) as Block;
    ok = T.eq(logger, "live", b.on, true) && ok;
    ok = T.eq(logger, "bpm", b.big, "148") && ok;
    ok = T.eq(logger, "level on the arc", b.arc, Blk.FILL) && ok;
    ok = T.eq(logger, "level", b.pct, 62) && ok;
    ok = T.eq(logger, "green", b.color, Col.GOOD) && ok;
    // it drops: the block stays, grey, with only its plain track and nothing below
    f.gone(Sn.HR);
    T.step(v, 420, 198);
    b = T.block(v, Sn.HR) as Block;
    ok = T.eq(logger, "still a block", v.blockCount(), 1) && ok;
    ok = T.eq(logger, "not live", b.on, false) && ok;
    ok = T.eq(logger, "no figure", b.big, "") && ok;
    ok = T.eq(logger, "no text below", b.note, "") && ok;
    ok = T.eq(logger, "plain grey track", b.arc, Blk.TRACK) && ok;
    ok = T.eq(logger, "no reading icon", b.icon, -1) && ok;
    var s = v.model().slots[Sn.HR];
    ok = T.eq(logger, "nothing current kept: reading", s.a, null) && ok;
    ok = T.eq(logger, "nothing current kept: battery", s.pct, -1) && ok;
    // back, before its battery is read again: live, the figure, a plain grey arc
    f.set(Sn.HR, "27455", -1, 0, 131, null);
    T.step(v, 420, 198);
    b = T.block(v, Sn.HR) as Block;
    ok = T.eq(logger, "live again", b.on, true) && ok;
    ok = T.eq(logger, "new bpm", b.big, "131") && ok;
    ok = T.eq(logger, "battery not known yet", b.arc, Blk.TRACK) && ok;
    return ok;
}

(:test)
function testHistorySurvivesReopening(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    f.set(Sn.PWR, "12345", 85, 0, 250, null);
    f.set(Sn.RAD, "4321", -1, 2, 1, null);
    T.step(v, 420, 198);
    // the field is closed and opened again with nothing connected
    v = T.again();
    T.step(v, 420, 198);
    var ok = T.eq(logger, "two remembered", v.blockCount(), 2) && true;
    var p = T.block(v, Sn.PWR);
    var r = T.block(v, Sn.RAD);
    if (p == null || r == null) {
        logger.error("remembered blocks missing");
        return false;
    }
    ok = T.eq(logger, "power grey", p.on, false) && ok;
    ok = T.eq(logger, "power plain track", p.arc, Blk.TRACK) && ok;
    ok = T.eq(logger, "power no text", p.note, "") && ok;
    ok = T.eq(logger, "radar grey", r.on, false) && ok;
    ok = T.eq(logger, "radar plain track", r.arc, Blk.TRACK) && ok;
    ok = T.eq(logger, "radar no text", r.note, "") && ok;
    ok = T.eq(logger, "saved power battery", v.model().slots[Sn.PWR].hPct, 85) && ok;
    ok = T.eq(logger, "saved radar battery state", v.model().slots[Sn.RAD].hSt, 2) && ok;
    ok = T.eq(logger, "never connected: no strap", T.block(v, Sn.HR), null) && ok;
    ok = T.eq(logger, "never connected: no shifting", T.block(v, Sn.DI2), null) && ok;
    return ok;
}

(:test)
function testAnotherSensorInheritsNothing(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    var ok = true;
    f.set(Sn.PWR, "111", 80, 0, 200, null);
    T.step(v, 420, 198);
    // another power meter takes over, battery not read yet, and then drops
    f.set(Sn.PWR, "222", -1, 0, 210, null);
    T.step(v, 420, 198);
    var s = v.model().slots[Sn.PWR];
    ok = T.eq(logger, "record is the new one", s.hId, "222") && ok;
    ok = T.eq(logger, "without the old battery", s.hPct, -1) && ok;
    f.gone(Sn.PWR);
    T.step(v, 420, 198);
    var b = T.block(v, Sn.PWR) as Block;
    ok = T.eq(logger, "grey", b.on, false) && ok;
    ok = T.eq(logger, "no stored level", b.arc, Blk.TRACK) && ok;
    // and it is the new one that a reopened field remembers
    v = T.again();
    ok = T.eq(logger, "stored id", v.model().slots[Sn.PWR].hId, "222") && ok;
    return ok;
}

(:test)
function testStorageOnlyOnChanges(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    var ok = true;
    T.all(f);
    T.step(v, 420, 198);
    var n = v.model().saves;
    ok = T.eq(logger, "one write per sensor", n, 4) && ok;
    // readings move, nothing to store
    for (var i = 0; i < 30; i++) {
        f.set(Sn.PWR, "12345", 85, 0, 200 + i, null);
        f.set(Sn.RAD, "4321", 70, 0, i % 3, null);
        f.set(Sn.HR, "27455", 62, 0, 140 + i, null);
        T.step(v, 420, 198);
    }
    ok = T.eq(logger, "no write for readings", v.model().saves, n) && ok;
    f.set(Sn.HR, "27455", 61, 0, 150, null);
    T.step(v, 420, 198);
    ok = T.eq(logger, "one for a battery change", v.model().saves, n + 1) && ok;
    f.gone(Sn.HR);
    T.step(v, 420, 198);
    T.step(v, 420, 198);
    ok = T.eq(logger, "none for dropping", v.model().saves, n + 1) && ok;
    return ok;
}

(:test)
function testForgetOffline(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    T.all(f);
    T.step(v, 420, 198);
    f.gone(Sn.PWR);
    f.gone(Sn.RAD);
    T.step(v, 420, 198);
    var ok = T.eq(logger, "four blocks, two grey", v.blockCount(), 4) && true;
    ok = T.eq(logger, "forgotten", v.model().forget(), 2) && ok;
    T.step(v, 420, 198);
    ok = T.eq(logger, "two left", v.blockCount(), 2) && ok;
    ok = T.eq(logger, "connected ones stay", T.block(v, Sn.HR) != null && T.block(v, Sn.DI2) != null, true) && ok;
    v = T.again();
    ok = T.eq(logger, "gone from storage too", v.model().shown(Sn.PWR), false) && ok;
    ok = T.eq(logger, "the others are remembered", v.model().shown(Sn.HR), true) && ok;
    return ok;
}

// --- readings ----------------------------------------------------------------------------------

(:test)
function testZeroWattsIsAReading(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    var ok = true;
    f.set(Sn.PWR, "12345", 85, 0, 0, null);
    T.step(v, 420, 198);
    var b = T.block(v, Sn.PWR) as Block;
    ok = T.eq(logger, "0 W keeps the block on", b.on, true) && ok;
    ok = T.eq(logger, "0 W is shown", b.big, "0") && ok;
    // connected with no reading: a dash, still on
    f.set(Sn.PWR, "12345", 85, 0, null, null);
    T.step(v, 420, 198);
    b = T.block(v, Sn.PWR) as Block;
    ok = T.eq(logger, "no reading keeps the block on", b.on, true) && ok;
    ok = T.eq(logger, "no reading is a dash", b.big, Blk.DASH) && ok;
    return ok;
}

(:test)
function testPowerAverages(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    var m = v.model();
    var ok = true;
    var p = [100, 200, 300, 0, 0, 0, 400, 400, 400, 400] as Array<Number>;
    for (var i = 0; i < p.size(); i++) {
        f.set(Sn.PWR, "12345", 85, 0, p[i], null);
        T.step(v, 420, 198);
        if (i == 0) {
            ok = T.eq(logger, "3 s with one sample", m.powerAvg(3), null) && ok;
            ok = T.eq(logger, "instantaneous", m.powerAvg(1), 100) && ok;
        } else if (i == 1) {
            ok = T.eq(logger, "3 s with two of three", m.powerAvg(3), 150) && ok;
        } else if (i == 2) {
            ok = T.eq(logger, "3 s", m.powerAvg(3), 200) && ok;
        } else if (i == 5) {
            ok = T.eq(logger, "zeros count", m.powerAvg(3), 0) && ok;
            ok = T.eq(logger, "10 s with six of ten", m.powerAvg(10), null) && ok;
        } else if (i == 6) {
            ok = T.eq(logger, "10 s with seven of ten", m.powerAvg(10), 143) && ok;     // 1000 / 7
        }
    }
    ok = T.eq(logger, "10 s", m.powerAvg(10), 220) && ok;
    // seconds without a reading are left out, not taken as zero
    f.set(Sn.PWR, "12345", 85, 0, null, null);
    T.step(v, 420, 198);
    ok = T.eq(logger, "instantaneous: none", m.powerAvg(1), null) && ok;
    ok = T.eq(logger, "3 s over the two that are", m.powerAvg(3), 400) && ok;
    T.step(v, 420, 198);
    ok = T.eq(logger, "3 s with one of three", m.powerAvg(3), null) && ok;
    ok = T.eq(logger, "10 s over the eight that are", m.powerAvg(10), 238) && ok;      // 300 + 4 x 400 over 8
    // the window keeps filling while the sensor is away: nothing old comes back
    f.gone(Sn.PWR);
    for (var i = 0; i < 10; i++) {
        T.step(v, 420, 198);
    }
    f.set(Sn.PWR, "12345", 85, 0, 180, null);
    T.step(v, 420, 198);
    ok = T.eq(logger, "back: instantaneous", m.powerAvg(1), 180) && ok;
    ok = T.eq(logger, "back: no 10 s yet", m.powerAvg(10), null) && ok;
    return ok;
}

(:test)
function testRadarAndGear(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    var ok = true;
    T.all(f);
    T.step(v, 420, 198);
    var r = T.block(v, Sn.RAD) as Block;
    var g = T.block(v, Sn.DI2) as Block;
    ok = T.eq(logger, "vehicles", r.big, "2") && ok;
    ok = T.eq(logger, "car icon", r.icon, Pics.RADAR_ICON) && ok;
    ok = T.eq(logger, "no unit text", r.tag, "") && ok;
    ok = T.eq(logger, "chainring", g.big, "50") && ok;
    ok = T.eq(logger, "times", g.sep, "×") && ok;
    ok = T.eq(logger, "sprocket", g.big2, "17") && ok;
    // no vehicle is a reading; no reading is the name
    f.set(Sn.RAD, "4321", 70, 0, 0, null);
    f.set(Sn.DI2, "", -1, 0, null, null);
    T.step(v, 420, 198);
    r = T.block(v, Sn.RAD) as Block;
    g = T.block(v, Sn.DI2) as Block;
    ok = T.eq(logger, "no vehicles", r.big, "0") && ok;
    ok = T.eq(logger, "zero with the car icon", r.icon, Pics.RADAR_ICON) && ok;
    ok = T.eq(logger, "radar still on", r.on, true) && ok;
    ok = T.eq(logger, "no gear: name", g.note, Str.di2) && ok;
    ok = T.eq(logger, "no gear: no figure", g.big, "") && ok;
    ok = T.eq(logger, "shifting still on", g.on, true) && ok;
    f.set(Sn.RAD, "4321", 70, 0, null, null);
    T.step(v, 420, 198);
    r = T.block(v, Sn.RAD) as Block;
    ok = T.eq(logger, "no radar data: name", r.note, Str.radar) && ok;
    ok = T.eq(logger, "no radar data: no figure", r.big, "") && ok;
    ok = T.eq(logger, "no radar data: no car icon", r.icon, -1) && ok;
    // with the option off, just the names
    T.all(f);
    Cfg.extra = false;
    T.step(v, 420, 198);
    r = T.block(v, Sn.RAD) as Block;
    g = T.block(v, Sn.DI2) as Block;
    ok = T.eq(logger, "option off: radar", r.note, Str.radar) && ok;
    ok = T.eq(logger, "option off: shifting", g.note, Str.di2) && ok;
    Cfg.extra = true;
    return ok;
}

(:test)
function testDi2Animation(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    T.all(f);
    T.step(v, 420, 118);
    var ok = T.eq(logger, "connected Di2 advances even with no battery reading", v.di2Frame(), 1);
    T.canvas(209, 118);
    T.deepDraw(v, 6);
    ok = T.eq(logger, "redrawing at another size does not advance the frame", v.di2Frame(), 1) && ok;
    T.bb = null;
    T.step(v, 209, 118);
    ok = T.eq(logger, "the next sensor update advances the frame", v.di2Frame(), 2) && ok;

    f.gone(Sn.DI2);
    T.step(v, 209, 118);
    T.step(v, 209, 118);
    ok = T.eq(logger, "disconnected Di2 stays at rest", v.di2Frame(), 0) && ok;
    f.set(Sn.DI2, "", -1, 0, 50, 19);
    T.step(v, 209, 118);
    ok = T.eq(logger, "Di2 turns again on reconnection", v.di2Frame(), 1) && ok;
    Cfg.display[Sn.DI2] = DisplayMode.HIDDEN;
    T.step(v, 209, 118);
    ok = T.eq(logger, "hidden Di2 stays at rest", v.di2Frame(), 0) && ok;
    T.defaultDisplay();
    return ok;
}

(:test)
function testHeartRateZones(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var m = v.model();
    T.step(v, 420, 198);
    m.zones = [95, 114, 133, 152, 171, 190] as Array<Number>;
    var ok = T.eq(logger, "below zone 1", m.zone(94), 0) && true;
    ok = T.eq(logger, "zone 1 from its floor", m.zone(95), 1) && ok;
    ok = T.eq(logger, "zone 1 to its top", m.zone(114), 1) && ok;
    ok = T.eq(logger, "zone 2", m.zone(115), 2) && ok;
    ok = T.eq(logger, "zone 3", m.zone(152), 3) && ok;
    ok = T.eq(logger, "zone 4", m.zone(153), 4) && ok;
    ok = T.eq(logger, "zone 5", m.zone(172), 5) && ok;
    ok = T.eq(logger, "over the maximum", m.zone(210), 5) && ok;
    m.zones = null;
    ok = T.eq(logger, "no zones in the profile", m.zone(150), null) && ok;
    return ok;
}

// --- battery -----------------------------------------------------------------------------------

(:test)
function testBatteryOnTheArc(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    var ok = true;
    var pct = [100, 85, 21, 20, 11, 10, 0] as Array<Number>;
    var col = [Col.GOOD, Col.GOOD, Col.GOOD, Col.LOW, Col.LOW, Col.CRIT, Col.CRIT] as Array<Number>;
    for (var i = 0; i < pct.size(); i++) {
        f.set(Sn.PWR, "12345", pct[i], 2, 250, null);
        T.step(v, 420, 198);
        var b = T.block(v, Sn.PWR) as Block;
        ok = T.eq(logger, "fill at " + pct[i], b.arc, Blk.FILL) && ok;
        ok = T.eq(logger, "level " + pct[i], b.pct, pct[i]) && ok;
        ok = T.eq(logger, "colour at " + pct[i], b.color, col[i]) && ok;
    }
    // An ANT+ state is visualised by an approximate fill in the status colour.
    var st = [1, 2, 3, 4, 5] as Array<Number>;
    var stPct = [100, 80, 60, 20, 10] as Array<Number>;
    var stateColors = [Col.GOOD, Col.GOOD, Col.GOOD, Col.LOW, Col.CRIT] as Array<Number>;
    for (var i = 0; i < st.size(); i++) {
        f.set(Sn.RAD, "4321", -1, st[i], 1, null);
        T.step(v, 420, 198);
        var r = T.block(v, Sn.RAD) as Block;
        ok = T.eq(logger, "approximate fill for state " + st[i], r.arc, Blk.STATE) && ok;
        ok = T.eq(logger, "arc portion for state " + st[i], r.pct, stPct[i]) && ok;
        ok = T.eq(logger, "colour for state " + st[i], r.color, stateColors[i]) && ok;
        ok = T.eq(logger, "state " + st[i] + " keeps the block on", r.on, true) && ok;
    }
    // unknown: the plain arc, and the block as live as ever
    f.set(Sn.HR, "27455", -1, 0, 148, null);
    T.step(v, 420, 198);
    var h = T.block(v, Sn.HR) as Block;
    ok = T.eq(logger, "unknown: plain arc", h.arc, Blk.TRACK) && ok;
    ok = T.eq(logger, "unknown: live", h.on, true) && ok;
    ok = T.eq(logger, "unknown: figure", h.big, "148") && ok;
    return ok;
}

(:test)
function testBatteryNeedsItsSensor(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    var ok = true;
    // a reading that cannot be tied to a sensor is not shown and not stored
    f.set(Sn.PWR, "", 50, 2, 250, null);
    T.step(v, 420, 198);
    var b = T.block(v, Sn.PWR) as Block;
    ok = T.eq(logger, "no fill", b.arc, Blk.TRACK) && ok;
    ok = T.eq(logger, "figure all the same", b.big, "250") && ok;
    ok = T.eq(logger, "nothing stored", v.model().slots[Sn.PWR].hPct, -1) && ok;
    // out of range is no reading either
    f.set(Sn.PWR, "12345", 140, 9, 250, null);
    T.step(v, 420, 198);
    b = T.block(v, Sn.PWR) as Block;
    ok = T.eq(logger, "140 % and state 9: no fill", b.arc, Blk.TRACK) && ok;
    return ok;
}

// --- taps --------------------------------------------------------------------------------------

(:test)
function testTaps(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    var m = v.model();
    var ok = true;
    T.all(f);
    for (var i = 0; i < 12; i++) {
        T.step(v, 420, 198);
    }
    m.zones = [95, 114, 133, 152, 171, 190] as Array<Number>;
    // power: instantaneous -> 3 s -> 10 s -> instantaneous
    ok = T.eq(logger, "power tap 1", v.tap(52, 60), true) && ok;
    ok = T.eq(logger, "3 s", m.pSecs, 3) && ok;
    T.step(v, 420, 198);
    ok = T.eq(logger, "3 s is said", (T.block(v, Sn.PWR) as Block).tag, "3 s") && ok;
    ok = T.eq(logger, "power tap 2", v.tap(10, v.lay().yBase + 10), true) && ok;
    ok = T.eq(logger, "10 s", m.pSecs, 10) && ok;
    T.step(v, 420, 198);
    ok = T.eq(logger, "10 s is said", (T.block(v, Sn.PWR) as Block).tag, "10 s") && ok;
    ok = T.eq(logger, "power tap 3", v.tap(104, 0), true) && ok;
    ok = T.eq(logger, "instantaneous", m.pSecs, 1) && ok;
    T.step(v, 420, 198);
    ok = T.eq(logger, "plain again", (T.block(v, Sn.PWR) as Block).tag, "") && ok;
    // heart rate: bpm <-> zone
    ok = T.eq(logger, "hr tap 1", v.tap(367, 60), true) && ok;
    T.step(v, 420, 198);
    ok = T.eq(logger, "zone", (T.block(v, Sn.HR) as Block).big, "Z3") && ok;
    ok = T.eq(logger, "hr tap 2", v.tap(419, v.lay().yBase + 15), true) && ok;
    T.step(v, 420, 198);
    ok = T.eq(logger, "bpm", (T.block(v, Sn.HR) as Block).big, "148") && ok;
    // radar, shifting and outside the field: left to the Edge, nothing changes
    ok = T.eq(logger, "radar", v.tap(157, 60), false) && ok;
    ok = T.eq(logger, "shifting", v.tap(262, 60), false) && ok;
    ok = T.eq(logger, "above", v.tap(52, -1), false) && ok;
    ok = T.eq(logger, "below", v.tap(52, 198), false) && ok;
    ok = T.eq(logger, "under the row, in the empty part of the field", v.tap(52, 150), false) && ok;
    ok = T.eq(logger, "left", v.tap(-1, 60), false) && ok;
    ok = T.eq(logger, "right", v.tap(420, 60), false) && ok;
    ok = T.eq(logger, "power untouched", m.pSecs, 1) && ok;
    ok = T.eq(logger, "hr untouched", m.hrZone, false) && ok;
    // a grey block takes no taps
    f.gone(Sn.PWR);
    f.gone(Sn.HR);
    T.step(v, 420, 198);
    ok = T.eq(logger, "grey power", v.tap(52, 60), false) && ok;
    ok = T.eq(logger, "grey strap", v.tap(367, 60), false) && ok;
    ok = T.eq(logger, "power untouched 2", m.pSecs, 1) && ok;
    ok = T.eq(logger, "hr untouched 2", m.hrZone, false) && ok;
    return ok;
}

(:test)
function testTapAreasFollowTheBlocks(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    var m = v.model();
    var ok = true;
    // two blocks: power on the left half, strap on the right half
    f.set(Sn.PWR, "12345", 85, 0, 250, null);
    f.set(Sn.HR, "27455", 62, 0, 148, null);
    T.step(v, 420, 198);
    ok = T.eq(logger, "x=157 is power now", v.tap(157, 60), true) && ok;
    ok = T.eq(logger, "power moved on", m.pSecs, 3) && ok;
    ok = T.eq(logger, "x=262 is the strap now", v.tap(262, 60), true) && ok;
    ok = T.eq(logger, "hr moved on", m.hrZone, true) && ok;
    // three: power, radar, strap, 140 px each
    f.set(Sn.RAD, "4321", 70, 0, 1, null);
    T.step(v, 420, 198);
    ok = T.eq(logger, "x=157 is the radar now", v.tap(157, 60), false) && ok;
    ok = T.eq(logger, "x=139 is power", v.tap(139, 60), true) && ok;
    ok = T.eq(logger, "x=280 is the strap", v.tap(280, 60), true) && ok;
    ok = T.eq(logger, "power at 10 s", m.pSecs, 10) && ok;
    ok = T.eq(logger, "hr back to bpm", m.hrZone, false) && ok;
    // one: the strap alone takes the whole width
    f.gone(Sn.PWR);
    f.gone(Sn.RAD);
    T.step(v, 420, 198);
    ok = T.eq(logger, "still three blocks, two of them grey", v.blockCount(), 3) && ok;
    ok = T.eq(logger, "grey power takes none", v.tap(52, 60), false) && ok;
    m.forget();
    T.step(v, 420, 198);
    ok = T.eq(logger, "one block", v.blockCount(), 1) && ok;
    ok = T.eq(logger, "x=52 is the strap now", v.tap(52, 60), true) && ok;
    ok = T.eq(logger, "hr to zone", m.hrZone, true) && ok;
    // a narrower field: the areas come from the size it was drawn with
    T.step(v, 209, 118);
    ok = T.eq(logger, "outside the narrow field", v.tap(300, 60), false) && ok;
    ok = T.eq(logger, "below the low field", v.tap(100, 150), false) && ok;
    ok = T.eq(logger, "inside it", v.tap(208, 117), true) && ok;
    return ok;
}

// --- a half-width field (the Music screen) ---------------------------------------------------------

//! The Music screen of the Edge 850 puts two half-width fields under its controls (209 x 118,
//! like the layout "2 Fields B"): the same field chosen for both is two fields, each with all its
//! blocks. Within one of them, four blocks go in two rows of two, each cell its own touch area;
//! three stay in one row; in a full-width row (420 x 118) the four go side by side, each once.
(:test)
function testHalfWidthField(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    var m = v.model();
    var ok = true;
    T.all(f);
    var hs = [118, 120, 122] as Array<Number>;
    for (var k = 0; k < hs.size(); k++) {
        var h = hs[k];
        T.step(v, 209, h);
        var l = v.lay();
        var name = "209x" + h + ": ";
        ok = T.eq(logger, name + "rows", l.rows, 2) && ok;
        ok = T.eq(logger, name + "columns", l.cols, 2) && ok;
        ok = T.eq(logger, name + "space reserved for the standard reading", l.d, h / 2 - 29) && ok;
        ok = T.eq(logger, name + "picture inside", Pics.SIZES[l.img], 16) && ok;
        ok = T.eq(logger, name + "reading below the arc", l.yBase - Fnt.FIG[0] > l.cy + l.d / 2 - l.t, true) && ok;
        ok = T.eq(logger, name + "arc inside its cell", l.cy - l.d / 2 >= 1 && l.cy + l.d / 2 <= l.ch - 1, true) && ok;
        // power and radar on top, shifting and strap below
        for (var t = 0; t < Sn.N; t++) {
            var b = v.blockAt(t);
            ok = T.eq(logger, name + "type " + t, b.type, t) && ok;
            ok = T.eq(logger, name + "x0 " + t, b.x0, (t % 2 == 0) ? 0 : 104) && ok;
            ok = T.eq(logger, name + "x1 " + t, b.x1, (t % 2 == 0) ? 104 : 209) && ok;
            ok = T.eq(logger, name + "y0 " + t, b.y0, (t < 2) ? 0 : h / 2) && ok;
            ok = T.eq(logger, name + "y1 " + t, b.y1, (t < 2) ? h / 2 : h) && ok;
        }
    }
    // taps by cell: power and strap change, radar and shifting are left to the Edge
    T.step(v, 209, 118);
    ok = T.eq(logger, "power cell", v.tap(20, 20), true) && ok;
    ok = T.eq(logger, "3 s", m.pSecs, 3) && ok;
    ok = T.eq(logger, "power cell, last pixel", v.tap(103, 58), true) && ok;
    ok = T.eq(logger, "10 s", m.pSecs, 10) && ok;
    ok = T.eq(logger, "radar cell", v.tap(104, 0), false) && ok;
    ok = T.eq(logger, "shifting cell", v.tap(0, 59), false) && ok;
    ok = T.eq(logger, "strap cell", v.tap(150, 100), true) && ok;
    ok = T.eq(logger, "zone", m.hrZone, true) && ok;
    ok = T.eq(logger, "strap cell, last pixel", v.tap(208, 117), true) && ok;
    ok = T.eq(logger, "bpm again", m.hrZone, false) && ok;
    ok = T.eq(logger, "right of the field", v.tap(209, 60), false) && ok;
    ok = T.eq(logger, "below the field", v.tap(100, 118), false) && ok;
    ok = T.eq(logger, "power untouched", m.pSecs, 10) && ok;
    // three (the photo's power, radar and shifting): one row of 69 px columns
    f.gone(Sn.HR);
    T.step(v, 209, 118);
    m.forget();
    T.step(v, 209, 118);
    var l = v.lay();
    ok = T.eq(logger, "three: one row", l.rows, 1) && ok;
    ok = T.eq(logger, "three: three columns", l.cols, 3) && ok;
    ok = T.eq(logger, "three: radar in the middle", v.blockAt(1).x0, 69) && ok;
    ok = T.eq(logger, "three: tap on the radar", v.tap(100, 40), false) && ok;
    ok = T.eq(logger, "three: tap on power", v.tap(30, 40), true) && ok;
    // the strap is back, in a full-width row: four side by side, each sensor once
    f.set(Sn.HR, "27455", 62, 0, 148, null);
    T.step(v, 420, 118);
    l = v.lay();
    ok = T.eq(logger, "wide: one row", l.rows, 1) && ok;
    ok = T.eq(logger, "wide: four", v.blockCount(), 4) && ok;
    for (var t = 0; t < Sn.N; t++) {
        ok = T.eq(logger, "wide: type " + t + " once, in its column", v.blockAt(t).type == t && v.blockAt(t).x0 == t * 105, true) && ok;
    }
    ok = T.eq(logger, "wide: arcs of 84", l.d, 84) && ok;
    return ok;
}

//! The nominal 19 px readings, including both Di2 figures and the power-average label, fit in
//! the narrower column of the 2 x 2 grid. All reading icons use the same box height in both themes.
(:test)
function testReadingSizes(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    T.all(T.fake());
    v.model().pSecs = 10;
    for (var i = 0; i < 7; i++) {
        v.compute(new Activity.Info());
    }
    var bb = Graphics.createBufferedBitmap({:width => 209, :height => 118}).get() as Graphics.BufferedBitmap;
    var dc = bb.getDc();
    v.onUpdate(dc);
    var font = WatchUi.loadResource(Fnt.fig(0)) as Graphics.FontType;
    var caption = WatchUi.loadResource(Fnt.cap()) as Graphics.FontType;
    var ok = T.eq(logger, "one nominal digit height", Fnt.FIG[0], 19);
    ok = T.eq(logger, "icon box and nominal digits have the same height", Pics.ICON_HEIGHT, Fnt.FIG[0]) && ok;
    for (var i = 0; i < Pics.ICON_COUNT; i++) {
        var light = WatchUi.loadResource(Pics.icon(i, false)) as Graphics.BitmapType;
        var dark = WatchUi.loadResource(Pics.icon(i, true)) as Graphics.BitmapType;
        ok = T.eq(logger, "light icon height " + i, light.getHeight(), Pics.ICON_HEIGHT) && ok;
        ok = T.eq(logger, "dark icon height " + i, dark.getHeight(), Pics.ICON_HEIGHT) && ok;
        ok = T.eq(logger, "same width in both themes " + i, dark.getWidth(), light.getWidth()) && ok;
    }
    var gear = v.blockAt(Sn.DI2);
    var gearWidth = dc.getTextWidthInPixels(gear.big, font) + dc.getTextWidthInPixels(gear.big2, font)
        + dc.getTextWidthInPixels(gear.sep, caption) + 2 * v.GAPX;
    ok = T.eq(logger, "the whole gear fits at the standard size", gearWidth <= gear.x1 - gear.x0 - 6, true) && ok;
    var power = v.blockAt(Sn.PWR);
    var bolt = WatchUi.loadResource(Pics.icon(Pics.POWER_ICON, false)) as Graphics.BitmapType;
    var powerWidth = bolt.getWidth() + dc.getTextWidthInPixels(power.big, font)
        + dc.getTextWidthInPixels(power.tag, caption) + 2 * v.GAPX;
    ok = T.eq(logger, "the standard power reading fits with its label and icon", powerWidth <= power.x1 - power.x0 - 6, true) && ok;
    return ok;
}

//! Remembered sensors have a grey track and no reading in both supported layouts, regardless of
//! the battery that was stored.
(:test)
function testOfflineBlocksStayBlank(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    var ok = true;
    f.set(Sn.PWR, "12345", -1, 2, 250, null);
    f.set(Sn.RAD, "4321", 100, 0, 0, null);
    f.set(Sn.DI2, "8001", 60, 0, 50, 17);
    f.set(Sn.HR, "27455", -1, 0, 148, null);
    T.step(v, 420, 118);
    f.gone(Sn.PWR);
    f.gone(Sn.DI2);
    var sizes = [[420, 118], [209, 118], [420, 60]] as Array<Array<Number> >;
    var offline = [Sn.PWR, Sn.DI2] as Array<Number>;
    for (var i = 0; i < sizes.size(); i++) {
        T.step(v, sizes[i][0], sizes[i][1]);
        for (var j = 0; j < offline.size(); j++) {
            var b = T.block(v, offline[j]) as Block;
            ok = T.eq(logger, "grey track " + b.type, !b.on && b.arc == Blk.TRACK, true) && ok;
            ok = T.eq(logger, "empty reading " + b.type, b.big.length() == 0 && b.note.length() == 0 && b.icon < 0 && !b.drewNote, true) && ok;
        }
        var r = T.block(v, Sn.RAD) as Block;
        var h = T.block(v, Sn.HR) as Block;
        ok = T.eq(logger, "live radar with battery", r.on && r.arc == Blk.FILL && r.pct == 100, true) && ok;
        ok = T.eq(logger, "live strap with unknown battery", h.on && h.arc == Blk.TRACK && h.big.equals("148"), true) && ok;
    }
    return ok;
}

//! History is kept for the known sensor without being overwritten by an unknown one, while an
//! offline block always shows a clean grey track.
(:test)
function testAnonymousSensorKeepsHistory(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    var ok = true;
    f.set(Sn.HR, "27455", 62, 0, 148, null);
    T.step(v, 420, 118);
    f.gone(Sn.HR);
    T.step(v, 420, 118);
    var b = T.block(v, Sn.HR) as Block;
    ok = T.eq(logger, "known strap gone: plain grey track", !b.on && b.arc == Blk.TRACK && b.note.equals(""), true) && ok;
    // a strap that does not say who it is: live, no battery
    f.set(Sn.HR, "", -1, 0, 150, null);
    T.step(v, 420, 118);
    b = T.block(v, Sn.HR) as Block;
    ok = T.eq(logger, "unknown strap: live, plain track", b.on && b.arc == Blk.TRACK, true) && ok;
    f.gone(Sn.HR);
    T.step(v, 420, 118);
    b = T.block(v, Sn.HR) as Block;
    ok = T.eq(logger, "unknown strap gone: plain grey", !b.on && b.arc == Blk.TRACK, true) && ok;
    ok = T.eq(logger, "the record is kept", v.model().slots[Sn.HR].hPct, 62) && ok;
    // after reopening, the block is remembered and shown dimmed
    v = T.again();
    T.step(v, 420, 118);
    b = T.block(v, Sn.HR) as Block;
    ok = T.eq(logger, "reopened: remembered and grey", !b.on && b.arc == Blk.TRACK, true) && ok;
    return ok;
}

// --- the log ---------------------------------------------------------------------------------------

//! What goes to the log tells the detection, the battery sources and the drawing apart: the
//! field's real size, one line per sensor type when it changes, one per draw that changes.
(:test)
function testDiagnosticLog(logger as Test.Logger) as Boolean {
    var ok = true;
    var lines = [] as Array<String>;
    Log.keep = lines;
    // the real size of the field
    var v = T.fresh();
    var f = T.fake();
    var bb = Graphics.createBufferedBitmap({:width => 209, :height => 118}).get() as Graphics.BufferedBitmap;
    v.onLayout(bb.getDc());
    ok = T.eq(logger, "size logged", T.seen(lines, "layout 209x118"), true) && ok;
    // what is drawn: two rows of two, each block's battery
    T.all(f);
    v.compute(new Activity.Info());
    v.onUpdate(bb.getDc());
    ok = T.eq(logger, "edges logged", T.seen(lines, "edges="), true) && ok;
    ok = T.eq(logger, "draw logged", T.seen(lines, "draw 209x118 2x2 arc=30 | PWR live fill85 | RAD live fill70 | DI2 live track | HR live fill62"), true) && ok;
    var n = lines.size();
    v.compute(new Activity.Info());
    v.onUpdate(bb.getDc());
    ok = T.eq(logger, "nothing new, nothing logged", lines.size(), n) && ok;
    f.set(Sn.PWR, "12345", -1, 2, 250, null);
    v.compute(new Activity.Info());
    v.onUpdate(bb.getDc());
    ok = T.eq(logger, "ANT+ fill is logged separately", T.seen(lines, "PWR live approx80"), true) && ok;
    f.gone(Sn.PWR);
    v.compute(new Activity.Info());
    v.onUpdate(bb.getDc());
    ok = T.eq(logger, "the change logged", T.seen(lines, "PWR dimmed track"), true) && ok;
    // the real source: one line per sensor type, the reading left out
    lines = [] as Array<String>;
    Log.keep = lines;
    Cfg.ble = false;
    var src = new EdgeSource();
    var out = [new Live(), new Live(), new Live(), new Live()] as Array<Live>;
    var info = new Activity.Info();
    src.poll(info, 1000, out);
    src.tick(1000);
    ok = T.eq(logger, "power off", T.seen(lines, "PWR off | ant "), true) && ok;
    ok = T.eq(logger, "strap off: no heart rate", T.seen(lines, "HR off | heart rate no | battery: ble off in the settings -> none"), true) && ok;
    info.currentHeartRate = 150;
    info.currentPower = 250;
    for (var t = 0; t < Sn.N; t++) {
        out[t].clear();
    }
    src.poll(info, 2000, out);
    src.tick(2000);
    ok = T.eq(logger, "strap on with no battery", T.seen(lines, "HR on id=? | heart rate yes"), true) && ok;
    ok = T.eq(logger, "power on, sensor unknown", T.seen(lines, "PWR on id=? | ant "), true) && ok;
    ok = T.eq(logger, "power: no battery without the sensor", T.seen(lines, "power yes | battery: ant -, ble off in the settings -> none"), true) && ok;
    n = lines.size();
    info.currentHeartRate = 151;
    info.currentPower = 260;
    for (var t = 0; t < Sn.N; t++) {
        out[t].clear();
    }
    src.poll(info, 3000, out);
    src.tick(3000);
    ok = T.eq(logger, "new readings, no new lines", lines.size(), n) && ok;
    src.stop();
    Log.keep = null;
    return ok;
}

// --- layout ------------------------------------------------------------------------------------

(:test)
function testLayoutOnTheEdge850(logger as Test.Logger) as Boolean {
    var v = T.fresh();
    var f = T.fake();
    var ok = true;
    T.all(f);
    // four blocks in the field of two rows: arcs of 84 px (80 % of 105), 12 px from the top
    T.step(v, 420, 198);
    var l = v.lay();
    ok = T.eq(logger, "arc", l.d, 84) && ok;
    ok = T.eq(logger, "top margin", l.cy - l.d / 2, 12) && ok;
    ok = T.eq(logger, "four pixels below the rounded ends", l.yBase, 12 + 42 + 31 + 4 + 19) && ok;
    ok = T.eq(logger, "picture inside", Pics.SIZES[l.img], 48) && ok;
    // the same arcs in one row of the Edge (118 px) and on the whole screen
    T.step(v, 420, 118);
    ok = T.eq(logger, "one row: same arc", v.lay().d, 84) && ok;
    ok = T.eq(logger, "one row: it fits", v.lay().yBase <= 115, true) && ok;
    T.step(v, 420, 600);
    ok = T.eq(logger, "whole screen: same arc", v.lay().d, 84) && ok;
    ok = T.eq(logger, "whole screen: at the top", v.lay().cy - v.lay().d / 2, 12) && ok;
    // every size the Edge 850 gives a field, with one to four blocks: all of it inside
    var sizes = [[420, 600], [420, 299], [420, 236], [420, 208], [420, 200], [420, 198], [420, 150], [420, 148],
                 [420, 122], [420, 120], [420, 118], [420, 110], [420, 103], [420, 60], [209, 122], [209, 120], [209, 118]] as Array<Array<Number> >;
    for (var n = 4; n >= 1; n--) {
        if (n == 3) {
            f.gone(Sn.DI2);
        } else if (n == 2) {
            f.gone(Sn.RAD);
        } else if (n == 1) {
            f.gone(Sn.PWR);
        }
        if (n < 4) {
            // it drops, and its grey block is told to go
            T.step(v, 420, 198);
            v.model().forget();
        }
        for (var i = 0; i < sizes.size(); i++) {
            var w = sizes[i][0];
            var h = sizes[i][1];
            T.step(v, w, h);
            l = v.lay();
            var name = n + " in " + w + "x" + h + ": ";
            ok = T.eq(logger, name + "blocks", v.blockCount(), n) && ok;
            // four in a half-width field go in two rows of two; anything else in one row
            ok = T.eq(logger, name + "rows", l.rows, (n == 4 && w < 400) ? 2 : 1) && ok;
            ok = T.eq(logger, name + "a cell each", l.rows * l.cols, n) && ok;
            ok = T.eq(logger, name + "arc inside, top", l.cy - l.d / 2 >= 1, true) && ok;
            ok = T.eq(logger, name + "arc inside, bottom", l.cy + l.d / 2 <= l.ch - 1, true) && ok;
            ok = T.eq(logger, name + "arc inside its column", l.d <= w / l.cols, true) && ok;
            ok = T.eq(logger, name + "figures inside", l.yBase <= l.ch - 1, true) && ok;
            var arcBottom = l.cy + l.r / 1.41421356f + l.t / 2.0f - 0.5f;
            var gap = l.yBase - Fnt.FIG[0] - arcBottom;
            ok = T.eq(logger, name + "figures close to the ends of the arc", gap >= 4.0f && gap < 5.001f, true) && ok;
            // the cells cover the field without overlapping
            var area = 0;
            for (var j = 0; j < v.blockCount(); j++) {
                var b = v.blockAt(j);
                area += (b.x1 - b.x0) * ((l.rows == 2) ? b.y1 - b.y0 : h);
            }
            ok = T.eq(logger, name + "cells cover the field", area, w * h) && ok;
        }
    }
    return ok;
}

(:test)
function testEveryStateDraws(logger as Test.Logger) as Boolean {
    // Nothing here may throw, whatever the field's size.
    var sizes = [[420, 600], [420, 198], [420, 118], [420, 103], [420, 60], [209, 118]] as Array<Array<Number> >;
    var v = T.fresh();
    var f = T.fake();
    for (var pass = 0; pass < 5; pass++) {
        if (pass == 0) {
            T.all(f);
        } else if (pass == 1) {
            // no readings, states only, a level of 0 %
            f.set(Sn.PWR, "12345", 0, 0, null, null);
            f.set(Sn.RAD, "4321", -1, 4, null, null);
            f.set(Sn.DI2, "8001", -1, 5, null, null);
            f.set(Sn.HR, "27455", -1, 1, null, null);
        } else if (pass == 2) {
            // long figures and both modes
            f.set(Sn.PWR, "12345", 100, 0, 1888, null);
            f.set(Sn.RAD, "4321", 100, 0, 18, null);
            f.set(Sn.DI2, "8001", 100, 0, 53, 34);
            f.set(Sn.HR, "27455", 100, 0, 188, null);
            v.model().pSecs = 10;
            v.model().hrZone = true;
        } else if (pass == 3) {
            // all gone, with what was stored
            for (var t = 0; t < Sn.N; t++) {
                f.gone(t);
            }
        } else {
            v.model().forget();
        }
        for (var i = 0; i < sizes.size(); i++) {
            T.step(v, sizes[i][0], sizes[i][1]);
        }
    }
    return T.eq(logger, "nothing left at the end", v.blockCount(), 0);
}

//! The Edge can change its display mode while the same field is open and has already cached its icons.
(:test)
function testAutomaticTheme(logger as Test.Logger) as Boolean {
    Application.Storage.clearValues();
    var f = new FakeSource();
    var v = new ThemeTestView(f);
    T.defaultDisplay();
    T.all(f);
    var lines = [] as Array<String>;
    Log.keep = lines;
    try {
        T.step(v, 209, 118);
        var ok = T.eq(logger, "light appearance", T.seen(lines, "theme=light"), true);
        T.canvas(209, 118);
        v.background = Graphics.COLOR_BLACK;
        T.deepDraw(v, 6);
        ok = T.eq(logger, "the field follows the Edge into dark mode", T.seen(lines, "theme=dark"), true) && ok;
        ok = T.eq(logger, "all four blocks remain in place", v.blockCount(), 4) && ok;
        lines = [] as Array<String>;
        Log.keep = lines;
        v.background = Graphics.COLOR_WHITE;
        T.deepDraw(v, 6);
        ok = T.eq(logger, "the same field returns to light mode", T.seen(lines, "theme=light"), true) && ok;
        T.deepDraw(v, 6);
        ok = T.eq(logger, "no new log when the appearance is unchanged", lines.size(), 1) && ok;
        return ok;
    } finally {
        T.bb = null;
        Log.keep = null;
    }
}

//! The Connect IQ stack is small, and running out of it on the Edge closes the field in the
//! middle of a ride. Here the fullest strip is drawn (four blocks with their pictures and icons,
//! the averaged power, the zone, the gear, the ANT+ state fills; then the four dimmed; then the low
//! strip) and a second of the real source is run, each from DEEP calls
//! further down than the test runner already puts them.
//! Measured on 2026-12-11 with calls as light as these: the drawing and the real source's second
//! both give way at 8 of them (re-measured after the two-row layout and the per-sensor log were
//! added, which were kept out of the deep frames for it). Before the drawing was flattened it
//! gave way at 4.
//! If this fails, a change has eaten into that margin: flatten the calls again (see onUpdate()
//! and compute() in SensorPageView) rather than lowering the number here.
(:test)
function testStackRoom(logger as Test.Logger) as Boolean {
    var deep = 6;
    var v = T.fresh();
    var f = T.fake();
    T.info = new Activity.Info();
    T.canvas(420, 198);
    f.set(Sn.PWR, "12345", 100, 0, 1888, null);
    f.set(Sn.RAD, "4321", -1, 4, 18, null);
    f.set(Sn.DI2, "8001", -1, 2, 53, 34);
    f.set(Sn.HR, "27455", 9, 0, 188, null);
    v.model().pSecs = 10;
    v.model().hrZone = true;
    T.deepCompute(v, deep);
    T.deepDraw(v, deep);
    var ok = T.eq(logger, "four blocks", v.blockCount(), 4);
    // the half-width field: two rows of two, readings under the arcs
    T.canvas(209, 118);
    T.deepDraw(v, deep);
    ok = T.eq(logger, "two rows", v.lay().rows, 2) && ok;
    T.canvas(420, 198);
    for (var t = 0; t < Sn.N; t++) {
        f.gone(t);
    }
    T.deepCompute(v, deep);
    T.deepDraw(v, deep);
    ok = T.eq(logger, "four dimmed", v.blockCount(), 4) && ok;
    ok = T.eq(logger, "dimmed", v.blockAt(0).on, false) && ok;
    T.canvas(209, 118);
    T.deepDraw(v, deep);
    T.canvas(420, 198);
    // the low strip and the message of an empty field
    T.canvas(420, 60);
    T.deepDraw(v, deep);
    v.model().forget();
    T.deepDraw(v, deep);
    ok = T.eq(logger, "none left", v.blockCount(), 0) && ok;
    // the real source, on the activity's own data
    Application.Storage.clearValues();
    v = new SensorPageView(new EdgeSource());
    Cfg.ble = true;
    Cfg.di2 = true;
    T.defaultDisplay();
    var i = new Activity.Info();
    i.currentPower = 250;
    i.currentHeartRate = 150;
    i.rearDerailleurIndex = 5;
    i.frontDerailleurIndex = 2;
    i.frontDerailleurSize = 50;
    i.rearDerailleurSize = 17;
    T.info = i;
    T.canvas(420, 198);
    T.deepCompute(v, deep);
    T.deepDraw(v, deep);
    ok = T.eq(logger, "power, shifting and strap from the activity", v.blockCount(), 3) && ok;
    var g = T.block(v, Sn.DI2);
    ok = T.eq(logger, "the gear", (g != null) ? g.big + g.sep + g.big2 : "", "50×17") && ok;
    v.model().source().stop();
    Application.Storage.clearValues();
    T.bb = null;
    T.info = null;
    return ok;
}

// --- settings --------------------------------------------------------------------------------

//! Visibility choices override the old shared option independently and keep the sensor history.
(:test)
function testDisplayModes(logger as Test.Logger) as Boolean {
    var saved = [] as Array<Number>;
    var extra = Cfg.flag("extra", true);
    for (var t = 0; t < Sn.N; t++) {
        var value = Application.Properties.getValue(Cfg.DISPLAY_KEYS[t]);
        saved.add(value instanceof Lang.Number ? value : DisplayMode.DEFAULT);
    }
    try {
        for (var t = 0; t < Sn.N; t++) {
            Cfg.set(Cfg.DISPLAY_KEYS[t], DisplayMode.DEFAULT);
        }
        var v = T.fresh();
        var f = T.fake();
        T.all(f);
        f.set(Sn.RAD, "4321", 70, 0, 0, null);
        Cfg.set("extra", false);
        T.step(v, 209, 118);
        var r = T.block(v, Sn.RAD) as Block;
        var g = T.block(v, Sn.DI2) as Block;
        var ok = T.eq(logger, "legacy radar name", r.note, Str.radar);
        ok = T.eq(logger, "legacy radar battery", r.arc, Blk.FILL) && ok;
        ok = T.eq(logger, "legacy Di2 name", g.note, Str.di2) && ok;

        Cfg.set("showPower", DisplayMode.BATTERY);
        Cfg.set("showRadar", DisplayMode.READING);
        Cfg.set("showDi2", DisplayMode.HIDDEN);
        T.step(v, 209, 118);
        var p = T.block(v, Sn.PWR) as Block;
        r = T.block(v, Sn.RAD) as Block;
        ok = T.eq(logger, "battery-only power retains fill", p.pct, 85) && ok;
        ok = T.eq(logger, "battery-only power has no text or reading icon", p.big.length() == 0 && p.note.length() == 0 && p.icon < 0, true) && ok;
        ok = T.eq(logger, "battery-only power leaves taps to the Edge", v.tap(30, 45), false) && ok;
        ok = T.eq(logger, "reading-only radar has no battery arc", r.arc, Blk.NO_ARC) && ok;
        ok = T.eq(logger, "reading-only radar still shows zero cars", r.big, "0") && ok;
        ok = T.eq(logger, "reading-only radar still has its car", r.icon, Pics.RADAR_ICON) && ok;
        ok = T.eq(logger, "hidden Di2 has no block", T.block(v, Sn.DI2), null) && ok;
        ok = T.eq(logger, "hidden Di2 is still connected in the model", v.model().slots[Sn.DI2].conn, true) && ok;
        ok = T.eq(logger, "three sensors use one row in a half-width field", v.lay().rows, 1) && ok;
        ok = T.eq(logger, "last sensor takes the last column", (T.block(v, Sn.HR) as Block).x0, 139) && ok;
        T.step(v, 420, 118);
        ok = T.eq(logger, "reading shifts left in a full-width field", (T.block(v, Sn.HR) as Block).x0, 280) && ok;

        f.gone(Sn.RAD);
        Cfg.set("showDi2", DisplayMode.BOTH);
        T.step(v, 209, 118);
        r = T.block(v, Sn.RAD) as Block;
        g = T.block(v, Sn.DI2) as Block;
        ok = T.eq(logger, "disconnected reading-only radar is blank below the icon", !r.on && r.arc == Blk.NO_ARC && r.big.length() == 0 && r.note.length() == 0, true) && ok;
        ok = T.eq(logger, "Di2 shows the current gear again", g.big + g.sep + g.big2, "50×17") && ok;
        ok = T.eq(logger, "four sensors use both rows again", v.lay().rows, 2) && ok;

        Cfg.load();
        ok = T.eq(logger, "power selection survived reloading", Cfg.mode(Sn.PWR), DisplayMode.BATTERY) && ok;
        ok = T.eq(logger, "radar selection survived reloading", Cfg.mode(Sn.RAD), DisplayMode.READING) && ok;
        for (var t = 0; t < Sn.N; t++) {
            Cfg.set(Cfg.DISPLAY_KEYS[t], DisplayMode.HIDDEN);
        }
        T.step(v, 209, 118);
        ok = T.eq(logger, "all hidden is a valid empty field", v.blockCount(), 0) && ok;
        return ok;
    } finally {
        for (var t = 0; t < Sn.N; t++) {
            Cfg.set(Cfg.DISPLAY_KEYS[t], saved[t]);
        }
        Cfg.set("extra", extra);
    }
}

//! The on-device menus, battery switches and Bluetooth name controls.
(:test)
function testSettingsMenu(logger as Test.Logger) as Boolean {
    var keys = ["ble", "di2"] as Array<String>;
    var root = new SettingsMenu();
    var m = SettingsPages.batteries();
    var d = new SettingsMenuDelegate();
    var ok = T.eq(logger, "display is first", (root.getItem(0) as WatchUi.MenuItem).getId(), "display");
    ok = T.eq(logger, "batteries are second", (root.getItem(1) as WatchUi.MenuItem).getId(), "batteries") && ok;
    ok = T.eq(logger, "forget is third", (root.getItem(2) as WatchUi.MenuItem).getId(), "forget") && ok;
    ok = T.eq(logger, "names belong under batteries", (m.getItem(2) as WatchUi.MenuItem).getId(), "identification") && ok;
    var sensors = SettingsPages.visibility();
    var radar = sensors.getItem(Sn.RAD) as WatchUi.MenuItem;
    ok = T.eq(logger, "visibility gives radar its own row", radar.getId(), Sn.RAD) && ok;
    ok = T.eq(logger, "visibility shows the current selection", radar.getSubLabel(), SettingsPages.modeLabel(Cfg.mode(Sn.RAD))) && ok;
    var choices = SettingsPages.choices(radar.getLabel(), DisplayMode.READING);
    ok = T.eq(logger, "reading-only choice can be marked current", (choices.getItem(1) as WatchUi.MenuItem).getSubLabel(), Str.s(Rez.Strings.vCurrent)) && ok;
    ok = T.eq(logger, "last visibility choice hides the sensor", (choices.getItem(3) as WatchUi.MenuItem).getId(), DisplayMode.HIDDEN) && ok;
    for (var i = 0; i < keys.size(); i++) {
        var it = m.getItem(i);
        if (!(it instanceof WatchUi.ToggleMenuItem)) {
            return T.eq(logger, "item " + i, "not a switch", "a switch");
        }
        ok = T.eq(logger, "switch " + i, it.getId(), keys[i]) && ok;
        for (var pass = 0; pass < 2; pass++) {
            var on = pass == 0;
            it.setEnabled(on);
            d.onSelect(it);
            var now = (i == 0) ? Cfg.ble : Cfg.di2;
            ok = T.eq(logger, keys[i] + " " + on, now, on) && ok;
            ok = T.eq(logger, keys[i] + " stored " + on, Application.Properties.getValue(keys[i]), on) && ok;
        }
    }
    var di2Name = SettingsPages.identification().getItem(1);
    if (di2Name == null) {
        return T.eq(logger, "optional Di2 name", null, "di2Name");
    }
    ok = T.eq(logger, "optional Di2 name", di2Name.getId(), "di2Name") && ok;
    Cfg.set("di2Name", "");
    var editor = new BleNameEditor(di2Name, "di2Name");
    // The settings area is below the Edge's native header.
    var canvas = Graphics.createBufferedBitmap({:width => 420, :height => 512}).get() as Graphics.BufferedBitmap;
    editor.onUpdate(canvas.getDc());
    // Enter RDR9250 1A2C, then replace C with B. Exercise letters, digits, space and delete.
    var taps = [[147, 209], [126, 263], [147, 209], [357, 155], [63, 155], [189, 155], [399, 155],
                [105, 425], [21, 155], [42, 263], [63, 155], [168, 317], [315, 425], [252, 317]] as Array<Array<Number> >;
    for (var i = 0; i < taps.size(); i++) {
        ok = T.eq(logger, "keyboard tap asks to redraw " + i, editor.tap(taps[i][0], taps[i][1]), :redraw) && ok;
    }
    ok = T.eq(logger, "typing doesn't save yet", Cfg.di2Name, "") && ok;
    ok = T.eq(logger, "save name", editor.save(), true) && ok;
    ok = T.eq(logger, "stored Bluetooth name", Cfg.di2Name, "RDR9250 1A2B") && ok;
    ok = T.eq(logger, "menu shows the stored name", di2Name.getSubLabel(), "RDR9250 1A2B") && ok;
    ok = T.eq(logger, "clear asks to redraw", editor.tap(210, 479), :redraw) && ok;
    ok = T.eq(logger, "save empty name", editor.save(), true) && ok;
    ok = T.eq(logger, "clearing restores automatic detection", Cfg.di2Name, "") && ok;
    ok = T.eq(logger, "menu shows automatic again", di2Name.getSubLabel(), Str.s(Rez.Strings.vAuto)) && ok;
    // as installed
    Cfg.set("ble", true);
    Cfg.set("di2", true);
    Cfg.ble = false;
    return ok;
}

// --- the Edge's own data -------------------------------------------------------------------------

(:test)
function testEdgeSourceFromTheActivity(logger as Test.Logger) as Boolean {
    // In the simulator no ANT+ channel is tracking: what remains is the activity's own data.
    Cfg.ble = false;
    Cfg.di2 = false;
    Cfg.extra = true;
    var src = new EdgeSource();
    var out = [new Live(), new Live(), new Live(), new Live()] as Array<Live>;
    var info = new Activity.Info();
    var ok = true;
    // nothing arriving: nothing connected, whatever the Edge has paired
    src.poll(info, 1000, out);
    for (var t = 0; t < Sn.N; t++) {
        ok = T.eq(logger, "idle " + t, out[t].conn, false) && ok;
    }
    // 0 W and a heart rate are data
    info.currentPower = 0;
    info.currentHeartRate = 150;
    for (var t = 0; t < Sn.N; t++) {
        out[t].clear();
    }
    src.poll(info, 2000, out);
    ok = T.eq(logger, "0 W connects", out[Sn.PWR].conn, true) && ok;
    ok = T.eq(logger, "0 W is the reading", out[Sn.PWR].a, 0) && ok;
    ok = T.eq(logger, "heart rate connects", out[Sn.HR].conn, true) && ok;
    ok = T.eq(logger, "bpm", out[Sn.HR].a, 150) && ok;
    ok = T.eq(logger, "no radar", out[Sn.RAD].conn, false) && ok;
    ok = T.eq(logger, "no shifting", out[Sn.DI2].conn, false) && ok;
    // a gap shorter than the grace time: still connected, with no reading
    info.currentPower = null;
    for (var t = 0; t < Sn.N; t++) {
        out[t].clear();
    }
    src.poll(info, 5000, out);
    ok = T.eq(logger, "short gap: connected", out[Sn.PWR].conn, true) && ok;
    ok = T.eq(logger, "short gap: no reading", out[Sn.PWR].a, null) && ok;
    // longer: gone, while the strap goes on
    for (var t = 0; t < Sn.N; t++) {
        out[t].clear();
    }
    src.poll(info, 7000, out);
    ok = T.eq(logger, "long gap: gone", out[Sn.PWR].conn, false) && ok;
    ok = T.eq(logger, "strap still there", out[Sn.HR].conn, true) && ok;
    // vehicles: a valid reading without targets is zero, no reading is nothing
    ok = T.eq(logger, "no radar reading", src.vehicles(null), null) && ok;
    ok = T.eq(logger, "no targets", src.vehicles([] as Array<AntPlus.RadarTarget>), 0) && ok;
    var near = new AntPlus.RadarTarget();
    near.threat = AntPlus.THREAT_LEVEL_VEHICLE_APPROACHING;
    var none = new AntPlus.RadarTarget();
    none.threat = AntPlus.THREAT_LEVEL_NO_THREAT;
    ok = T.eq(logger, "one vehicle among empty slots", src.vehicles([near, none, none] as Array<AntPlus.RadarTarget>), 1) && ok;
    src.stop();
    return ok;
}

(:test)
function testDi2BleWaitsWhileMoving(logger as Test.Logger) as Boolean {
    Cfg.ble = false;
    Cfg.di2 = true;
    Cfg.di2Name = "RDR9250 1A2B";
    var lines = [] as Array<String>;
    Log.keep = lines;
    var src = new EdgeSource();
    var out = [new Live(), new Live(), new Live(), new Live()] as Array<Live>;
    var info = new Activity.Info();
    info.rearDerailleurIndex = 5;
    info.currentSpeed = 5.0f;
    src.poll(info, 1000, out);
    var ok = T.eq(logger, "gear makes Di2 live", out[Sn.DI2].conn, true);
    src.tick(1000);
    ok = T.eq(logger, "Di2 waits for the bike to stop", T.seen(lines, "ble waiting for the bike to stop -> none"), true) && ok;
    ok = T.eq(logger, "no scan on the move", T.seen(lines, "BLE2 scan"), false) && ok;
    src.stop();
    Log.keep = null;
    Cfg.load();
    return ok;
}

// --- which sensor a Bluetooth name belongs to ----------------------------------------------------

(:test)
function testBluetoothNames(logger as Test.Logger) as Boolean {
    var ok = true;
    // Wahoo: the 16-bit ANT number as four hexadecimal digits (27455 = 0x6B3F)
    ok = T.eq(logger, "hex token", BleName.match("TICKR 6B3F", [27455] as Array<Number>), 27455) && ok;
    ok = T.eq(logger, "hex token, lower case", BleName.match("tickr 6b3f", [27455] as Array<Number>), 27455) && ok;
    ok = T.eq(logger, "another strap", BleName.match("TICKR 6B3E", [27455] as Array<Number>), 0) && ok;
    ok = T.eq(logger, "hex inside a longer word", BleName.match("TICKR6B3F", [27455] as Array<Number>), 0) && ok;
    // the number in decimal, alone or stuck to letters
    ok = T.eq(logger, "decimal", BleName.match("Stages 12345", [12345] as Array<Number>), 12345) && ok;
    ok = T.eq(logger, "decimal in a word", BleName.match("ASSIOMA12345L", [12345] as Array<Number>), 12345) && ok;
    ok = T.eq(logger, "leading zeros", BleName.match("HRM-Dual:012345", [12345] as Array<Number>), 12345) && ok;
    ok = T.eq(logger, "another number", BleName.match("Stages 12346", [12345] as Array<Number>), 0) && ok;
    ok = T.eq(logger, "part of a longer number", BleName.match("Stages 123456", [12345] as Array<Number>), 0) && ok;
    ok = T.eq(logger, "two digits are not enough", BleName.match("HRM 12", [12] as Array<Number>), 0) && ok;
    // the tail of a long number
    ok = T.eq(logger, "tail", BleName.match("Rally 345678", [12345678] as Array<Number>), 12345678) && ok;
    ok = T.eq(logger, "tail too short", BleName.match("Rally 678", [12345678] as Array<Number>), 0) && ok;
    // the first of several candidates that fits
    ok = T.eq(logger, "among several", BleName.match("TICKR 6B3F", [111, 27455, 222] as Array<Number>), 27455) && ok;
    ok = T.eq(logger, "no name", BleName.match("", [27455] as Array<Number>), 0) && ok;
    // a serial number read from the unit: the low 16 bits are the ANT number (1234567890 & 0xFFFF = 722)
    ok = T.eq(logger, "serial, low bits", BleName.serial("1234567890".toUtf8Array() as ByteArray, [722] as Array<Number>), 722) && ok;
    ok = T.eq(logger, "serial of another unit", BleName.serial("1234567891".toUtf8Array() as ByteArray, [722] as Array<Number>), 0) && ok;
    ok = T.eq(logger, "serial that says the number", BleName.serial("SN 27455".toUtf8Array() as ByteArray, [27455] as Array<Number>), 27455) && ok;
    ok = T.eq(logger, "empty serial", BleName.serial([]b, [722] as Array<Number>), 0) && ok;
    // a 12-speed Di2 rear derailleur or Shimano power meter advertises its model as its name
    ok = T.eq(logger, "derailleur", BleName.rd("RDR9250 1A2B"), true) && ok;
    ok = T.eq(logger, "derailleur, lower case", BleName.rd("rdr8150"), true) && ok;
    ok = T.eq(logger, "derailleur, hyphen", BleName.rd("RD-R7150"), true) && ok;
    ok = T.eq(logger, "wireless unit", BleName.rd("EW-WU111"), true) && ok;
    ok = T.eq(logger, "Shimano power meter is not rd", BleName.rd("FC-R9200-P"), false) && ok;
    ok = T.eq(logger, "strap", BleName.rd("TICKR 6B3F"), false) && ok;
    ok = T.eq(logger, "not at the start", BleName.rd("X RDR9250"), false) && ok;
    ok = T.eq(logger, "Shimano power meter", BleName.pm("FC-R9200-P"), true) && ok;
    ok = T.eq(logger, "Shimano power meter Ultegra", BleName.pm("FC-R8100-P"), true) && ok;
    ok = T.eq(logger, "Shimano power meter no hyphen", BleName.pm("FCR9200P"), true) && ok;
    ok = T.eq(logger, "derailleur is not pm", BleName.pm("RDR9250"), false) && ok;
    ok = T.eq(logger, "strap is not pm", BleName.pm("TICKR 6B3F"), false) && ok;
    ok = T.eq(logger, "crank without meter", BleName.pm("FC-R9200"), false) && ok;
    var di2 = [9250] as Array<Number>;
    var pwr = [9200] as Array<Number>;
    ok = T.eq(logger, "model is not the power ANT number", BleName.advertised(Sn.PWR, "FC-R9200-P", pwr, ""), 0) && ok;
    ok = T.eq(logger, "model is not the Di2 ANT number", BleName.advertised(Sn.DI2, "RD-R9250", di2, ""), 0) && ok;
    ok = T.eq(logger, "power with the real number", BleName.advertised(Sn.PWR, "FCR9200P 9200", pwr, ""), 9200) && ok;
    ok = T.eq(logger, "meter is not the Di2", BleName.advertised(Sn.DI2, "FCR9200P 9250", di2, ""), 0) && ok;
    ok = T.eq(logger, "Di2 is not the meter", BleName.advertised(Sn.PWR, "RD-R9250 9200", pwr, ""), 0) && ok;
    ok = T.eq(logger, "configured Di2 name without an ANT ID", BleName.advertised(Sn.DI2, "rdr9250 1A2B", [] as Array<Number>, "RDR9250 1A2B"), BleName.EXACT) && ok;
    ok = T.eq(logger, "different Di2 with same model", BleName.advertised(Sn.DI2, "rdr9250 2A2B", di2, "RDR9250 1A2B"), 0) && ok;
    // a serial number in the log: its length and its end only
    ok = T.eq(logger, "serial for the log", BleName.tail("AB1234567890".toUtf8Array() as ByteArray), "12 chars, ends '567890'") && ok;
    ok = T.eq(logger, "short serial for the log", BleName.tail("A12".toUtf8Array() as ByteArray), "3 chars, ends 'A12'") && ok;
    ok = T.eq(logger, "no serial for the log", BleName.tail(null), "none") && ok;
    return ok;
}
