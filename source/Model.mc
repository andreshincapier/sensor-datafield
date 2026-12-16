import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.UserProfile;

//! One sensor type: what is connected now, and the last sensor of the type that really was.
class Slot {
    var conn as Boolean = false;    // connected right now
    var id as String = "";          // the connected sensor ("" when it cannot be told)
    var pct as Number = -1;         // its battery percentage, -1 when unknown
    var st as Number = 0;           // its battery state (1 new .. 5 critical) when there is no percentage
    var a as Number?;               // reading: watts, vehicles, chainring teeth, beats per minute
    var b as Number?;               // reading: sprocket teeth

    // The last sensor of this type that was really connected, kept in Application.Storage.
    var hist as Boolean = false;
    var hId as String = "";
    var hPct as Number = -1;        // its last valid battery percentage
    var hSt as Number = 0;          // or its last valid battery state
}

//! The state behind the page: the four sensor types, the power averages and what a tap changes.
class Model {
    var slots as Array<Slot>;
    var pSecs as Number = 1;            // power shown: 1 instantaneous, 3 or 10 second average
    var hrZone as Boolean = false;      // heart rate shown as its zone instead of beats per minute
    var zones as Array<Number>?;        // cycling heart rate zones of the user profile
    var saves as Number = 0;            // writes to Application.Storage so far

    hidden var mSrc as Source;
    hidden var mLive as Array<Live>;
    hidden var mPw as Array<Number?>;   // power at the last ten compute() calls (one a second)
    hidden var mPwI as Number = 0;      // where the next one goes
    hidden var mZoneAt as Number = 0;
    hidden var mZoneRead as Boolean = false;

    function initialize(src as Source) {
        mSrc = src;
        slots = [new Slot(), new Slot(), new Slot(), new Slot()] as Array<Slot>;
        mLive = [new Live(), new Live(), new Live(), new Live()] as Array<Live>;
        mPw = [null, null, null, null, null, null, null, null, null, null] as Array<Number?>;
        for (var t = 0; t < Sn.N; t++) {
            load(t);
        }
    }

    function source() as Source {
        return mSrc;
    }

    //! Where the source writes what it finds this second: one cleared entry per sensor type.
    function live() as Array<Live> {
        for (var t = 0; t < Sn.N; t++) {
            mLive[t].clear();
        }
        return mLive;
    }

    //! Once a second, from compute(), after the source has filled live(). `now` is in milliseconds.
    function update(now as Number) as Void {
        for (var t = 0; t < Sn.N; t++) {
            apply(t, mLive[t]);
        }
        // The averaging window keeps filling whatever the block shows; no reading is no sample,
        // never a zero.
        var p = slots[Sn.PWR];
        mPw[mPwI] = p.conn ? p.a : null;
        mPwI = (mPwI + 1) % 10;
        if (!mZoneRead || now - mZoneAt > 60000) {
            mZoneRead = true;
            mZoneAt = now;
            readZones();
        }
    }

    hidden function apply(t as Number, l as Live) as Void {
        var s = slots[t];
        if (!l.conn) {
            // Nothing of a sensor that is gone is kept as if it were current.
            s.conn = false;
            s.id = "";
            s.pct = -1;
            s.st = 0;
            s.a = null;
            s.b = null;
            return;
        }
        var changed = false;
        if (!s.hist) {
            s.hist = true;
            s.hId = l.id;
            s.hPct = -1;
            s.hSt = 0;
            changed = true;
        } else if (l.id.length() > 0 && !l.id.equals(s.hId)) {
            // Another sensor of the same type takes the record over and inherits no battery.
            // (A record without identifier just learns who it was.)
            if (s.hId.length() > 0) {
                s.hPct = -1;
                s.hSt = 0;
            }
            s.hId = l.id;
            changed = true;
        }
        s.conn = true;
        s.id = l.id;
        s.a = l.a;
        s.b = l.b;
        // A battery reading counts only together with the sensor it was read from.
        var known = l.id.length() > 0;
        s.pct = (known && l.pct >= 0 && l.pct <= 100) ? l.pct : -1;
        s.st = (known && s.pct < 0 && l.st >= 1 && l.st <= 5) ? l.st : 0;
        // The newest valid battery reading of this sensor is the one remembered.
        if (s.pct >= 0) {
            if (s.hPct != s.pct || s.hSt != 0) {
                s.hPct = s.pct;
                s.hSt = 0;
                changed = true;
            }
        } else if (s.st > 0) {
            if (s.hSt != s.st || s.hPct != -1) {
                s.hSt = s.st;
                s.hPct = -1;
                changed = true;
            }
        }
        if (changed) {
            save(t);
        }
    }

    //! Storage is written only when the remembered sensor or its battery changes.
    hidden function save(t as Number) as Void {
        var s = slots[t];
        try {
            Application.Storage.setValue("h" + t.toString(), [s.hId, s.hPct, s.hSt] as Array<Application.Storage.ValueType>);
            saves++;
        } catch (e) {
        }
    }

    hidden function load(t as Number) as Void {
        var v = null;
        try {
            v = Application.Storage.getValue("h" + t.toString());
        } catch (e) {
        }
        if (!(v instanceof Lang.Array) || v.size() < 3) {
            return;
        }
        var id = v[0];
        var pct = v[1];
        var st = v[2];
        if (!(id instanceof Lang.String) || !(pct instanceof Lang.Number) || !(st instanceof Lang.Number)) {
            return;
        }
        var s = slots[t];
        s.hist = true;
        s.hId = id;
        s.hPct = (pct >= 0 && pct <= 100) ? pct : -1;
        s.hSt = (s.hPct < 0 && st >= 1 && st <= 5) ? st : 0;
    }

    //! Forget the sensors that are not connected: their blocks disappear until they connect again.
    //! Returns how many were forgotten.
    function forget() as Number {
        var n = 0;
        for (var t = 0; t < Sn.N; t++) {
            var s = slots[t];
            if (s.hist && !s.conn) {
                s.hist = false;
                s.hId = "";
                s.hPct = -1;
                s.hSt = 0;
                try {
                    Application.Storage.deleteValue("h" + t.toString());
                } catch (e) {
                }
                n++;
            }
        }
        return n;
    }

    //! A block is drawn for a type that is connected or has been before.
    function shown(t as Number) as Boolean {
        var s = slots[t];
        return s.conn || s.hist;
    }

    // --- power -------------------------------------------------------------------------------

    //! Average of the last `n` seconds, or the latest reading for n = 1. A second without reading
    //! is left out, not counted as zero; with too few readings in the window (fewer than two of
    //! three, seven of ten) there is no average.
    function powerAvg(n as Number) as Number? {
        if (n <= 1) {
            return mPw[(mPwI + 9) % 10];
        }
        var sum = 0;
        var c = 0;
        for (var k = 1; k <= n; k++) {
            var v = mPw[(mPwI + 10 - k) % 10];
            if (v != null) {
                sum += v;
                c++;
            }
        }
        if (c < n - n / 3) {
            return null;
        }
        return Math.round(sum.toFloat() / c).toNumber();
    }

    //! Tap on the power block: instantaneous -> 3 s -> 10 s -> instantaneous.
    function nextPower() as Void {
        pSecs = (pSecs == 1) ? 3 : ((pSecs == 3) ? 10 : 1);
    }

    // --- heart rate --------------------------------------------------------------------------

    //! Tap on the heart rate block: beats per minute <-> zone.
    function toggleHr() as Void {
        hrZone = !hrZone;
    }

    hidden function readZones() as Void {
        try {
            var z = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_BIKING);
            if (z != null && z.size() >= 6) {
                zones = z;
            }
        } catch (e) {
        }
    }

    //! Zone of a heart rate with the profile's cycling zones: 0 below zone 1, then 1 to 5.
    //! Null when the profile has no zones.
    function zone(bpm as Number) as Number? {
        var z = zones;
        if (z == null || z.size() < 6) {
            return null;
        }
        if (bpm < z[0]) {
            return 0;
        }
        for (var i = 1; i <= 4; i++) {
            if (bpm <= z[i]) {
                return i;
            }
        }
        return 5;
    }
}
