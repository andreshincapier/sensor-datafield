import Toybox.Activity;
import Toybox.Ant;
import Toybox.AntPlus;
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.System;

//! Battery pages of an ANT+ shifting system (common page 82), kept per battery: this is how a
//! lone battery, the system's main one, is told from a group that reports several.
class ShiftListener extends AntPlus.ShiftingListener {
    var st as Array<Number>;        // state per battery identifier (0..15): 0 not seen, else 1..5
    var count as Number = 0;        // how many different batteries have reported

    function initialize() {
        ShiftingListener.initialize();
        st = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] as Array<Number>;
    }

    function onMessage(msg as Ant.Message) as Void {
        try {
            if (msg.messageId != Ant.MSG_ID_BROADCAST_DATA) {
                return;
            }
            var p = msg.getPayload();
            if (p.size() < 8 || (p[0] & 0x7F) != 0x52) {
                return;
            }
            var ident = (p[2] >> 4) & 0x0F;
            var s = (p[7] >> 4) & 0x07;
            if (s >= 1 && s <= 5) {
                if (st[ident] == 0) {
                    count++;
                }
                st[ident] = s;
            }
        } catch (e) {
        }
    }

    function clear() as Void {
        for (var i = 0; i < 16; i++) {
            st[i] = 0;
        }
        count = 0;
    }

    //! The state of the only battery that has reported, 0 when there is none or more than one.
    function only() as Number {
        if (count != 1) {
            return 0;
        }
        for (var i = 0; i < 16; i++) {
            if (st[i] > 0) {
                return st[i];
            }
        }
        return 0;
    }
}

//! The sensors as the Edge has them. Everything here only listens, except the short Bluetooth
//! connection that reads a battery level (BleBattery): nothing is paired, unpaired or configured,
//! so the Edge's own connections, radar alerts and recording stay as they are.
//!
//! Battery: ANT+ only says "new / good / OK / low / critical". The real percentage comes over
//! Bluetooth, from the sensors that publish it: power meter, radar and strap while they are
//! connected and, only while the bike stands still, the Di2. Both Bluetooth options can be disabled.
//!
//! What counts as connected:
//!   power     the ANT+ power channel is tracking a sensor, or the activity is getting power
//!             (0 W included: null is the only "no data")
//!   radar     the ANT+ radar channel is tracking a sensor
//!   shifting  the ANT+ shifting channel is tracking, or the activity has a gear position
//!   strap     the activity is getting a heart rate
//! A sensor that is only registered on the Edge is never taken as connected.
//!
//! Battery, per sensor:
//!   power     ANT+ state of each of its components (both pedals): the worst one; the real
//!             level over Bluetooth when the same device can be identified by number, serial, or name
//!   radar     ANT+ state of the radar itself; if it gives none and the radar is also a light of
//!             the Edge's light network, that light's state, but only when its serial number is
//!             the radar's (the same unit); the level over Bluetooth as for the power meter
//!   shifting  ANT+ state when the system reports a single battery (a Shimano system usually
//!             reports nothing through Connect IQ's shifting profile); the level over Bluetooth
//!             only while standing still
//!   strap     the level over Bluetooth, for a strap the Edge has over ANT+ (one it has over
//!             Bluetooth is left alone: its own link is not to be disturbed)
//!
//! For the log, one line per sensor type whenever what it says changes: whether it is connected
//! and how that was seen, which sensor it is, every battery source with what it gave, and what
//! is handed on to be drawn. With the view's "draw" lines it tells whether the detection, the
//! reading, the association with the sensor or the drawing is what fails.
class EdgeSource extends Source {
    const GRACE = 4000;             // activity data may miss this long before the sensor counts as gone
    const BATT_EVERY = 15000;       // how often the ANT+ battery pages are looked at
    const REG_EVERY = 60000;        // how often Bluetooth identity candidates are refreshed
    const NAMES = ["PWR", "RAD", "DI2", "HR"] as Array<String>;
    const STATES = ["dead", "closed", "searching", "tracking"] as Array<String>;

    hidden var mPwr as AntPlus.BikePower?;
    hidden var mRad as AntPlus.BikeRadar?;
    hidden var mSh as AntPlus.Shifting?;
    hidden var mShL as ShiftListener?;
    hidden var mBle as BleBattery?;

    hidden var mNo as Number = 0;                       // device number found by the last antState()
    hidden var mSeen as Array<Number>;                  // when the activity data last showed each type alive
    hidden var mHas as Array<Boolean>;                  // ...and whether it ever did
    hidden var mOn as Array<Boolean>;                   // connected at the last poll (to log changes)
    hidden var mWas as Array<String>;                   // the last log line of each type
    hidden var mAntSt as Array<Number>;                 // ANT+ battery state of power, radar, shifting
    hidden var mAntNo as Array<Number>;                 // the device number it was read from
    hidden var mAntTxt as Array<String>;                // and what each component said (for the log)
    hidden var mLight as AntPlus.LightNetwork?;         // the Edge's light network, once it is needed
    hidden var mLightSt as Number = 0;                  // battery state of the light that is the radar itself
    hidden var mLightTxt as String = "";                // what the light network said (for the log)
    hidden var mBattAt as Number = -100000;
    hidden var mHrCands as Array<Number>;               // ANT numbers of the straps registered and enabled
    hidden var mHrOne as String = "";                   // the strap, when only one is enabled
    hidden var mHrTxt as String = "";                   // the enabled straps, as the Edge has them (for the log)
    hidden var mHrAt as Number = -100000;
    hidden var mPwrCands as Array<Number>;              // number and serial of the same power meter
    hidden var mPwrAt as Number = -100000;
    hidden var mShCands as Array<Number>;               // number and serial of the same shifting system
    hidden var mShAt as Number = -100000;
    // What the last poll() saw of each type, for its log line (written from tick()): the state and
    // the device number of its ANT+ channel, 1 the activity has its data + 2 the gear's teeth, and
    // the numbers its Bluetooth battery is looked for by.
    hidden var mOut as Array<Live>?;
    hidden var mDgSt as Array<Number>;
    hidden var mDgNo as Array<Number>;
    hidden var mDgFl as Array<Number>;
    hidden var mDgC as Array<Array<Number>?>;
    hidden var mStarted as Boolean = false;

    function initialize() {
        Source.initialize();
        mSeen = [0, 0, 0, 0] as Array<Number>;
        mHas = [false, false, false, false] as Array<Boolean>;
        mOn = [false, false, false, false] as Array<Boolean>;
        mWas = ["", "", "", ""] as Array<String>;
        mAntSt = [0, 0, 0] as Array<Number>;
        mAntNo = [0, 0, 0] as Array<Number>;
        mAntTxt = ["", "", ""] as Array<String>;
        mDgSt = [-1, -1, -1, -1] as Array<Number>;
        mDgNo = [0, 0, 0, 0] as Array<Number>;
        mDgFl = [0, 0, 0, 0] as Array<Number>;
        mDgC = [null, null, null, null] as Array<Array<Number>?>;
        mHrCands = [] as Array<Number>;
        mPwrCands = [] as Array<Number>;
        mShCands = [] as Array<Number>;
        Log.start();
        // The Edge's own channels: creating these only listens to sensors it already has.
        try {
            mPwr = new AntPlus.BikePower(null);
        } catch (e) {
            Log.p("no ANT+ power: " + e.getErrorMessage());
        }
        try {
            mRad = new AntPlus.BikeRadar(null);
        } catch (e) {
            Log.p("no ANT+ radar: " + e.getErrorMessage());
        }
        try {
            var l = new ShiftListener();
            mShL = l;
            mSh = new AntPlus.Shifting(l);
        } catch (e) {
            Log.p("no ANT+ shifting: " + e.getErrorMessage());
        }
    }

    function settingsChanged() as Void {
        var b = mBle;
        if (!Cfg.ble && !Cfg.di2 && b != null) {
            b.stop();
            Log.p("BLE off");
        }
    }

    function stop() as Void {
        var b = mBle;
        if (b != null) {
            b.stop();
        }
    }

    function poll(info as Activity.Info, now as Number, out as Array<Live>) as Void {
        if (!mStarted) {
            mStarted = true;
            Log.p("start ble=" + Cfg.ble.toString() + " di2=" + Cfg.di2.toString() + " extra=" + Cfg.extra.toString() + " ant p/r/s=" + antState(mPwr).toString() + "/" + antState(mRad).toString() + "/" + antState(mSh).toString());
            registered();
        }
        var battDue = now - mBattAt >= BATT_EVERY;
        if (battDue) {
            mBattAt = now;
        }

        // --- power meter ---
        var o = out[Sn.PWR];
        var st = antState(mPwr);
        var no = st == AntPlus.DEVICE_STATE_TRACKING ? mNo : 0;
        var p = info.currentPower;
        mOut = out;
        if (p != null) {
            seen(Sn.PWR, now);
        }
        if (st == AntPlus.DEVICE_STATE_TRACKING) {
            o.conn = true;
            if (no > 0) {
                o.id = no.toString();
            }
        } else if (fresh(Sn.PWR, now)) {
            o.conn = true;          // arriving some other way (Bluetooth): connected, sensor unknown
        }
        if (o.conn) {
            o.a = p;
            if (Cfg.ble && (!mOn[Sn.PWR] || mDgNo[Sn.PWR] != no || now - mPwrAt >= REG_EVERY)) {
                mPwrAt = now;
                mPwrCands = batteryIds(mPwr, no, Sn.PWR);
            }
            if (no > 0) {
                var d = mPwr;
                if (d != null && (battDue || mAntNo[0] != no)) {
                    mAntSt[0] = antBatt(d, 0);
                    mAntNo[0] = no;
                }
                o.st = mAntSt[0];
            }
        }
        ble(Sn.PWR, o, mPwrCands, true, now);
        mDgSt[0] = st;
        mDgNo[0] = no;
        mDgFl[0] = (p != null) ? 1 : 0;

        // --- radar ---
        o = out[Sn.RAD];
        st = antState(mRad);
        no = mNo;
        var rad = mRad;
        if (rad != null && st == AntPlus.DEVICE_STATE_TRACKING) {
            o.conn = true;
            if (no > 0) {
                o.id = no.toString();
            }
            // Vehicles behind, only when they are shown: a valid reading without targets is 0,
            // no reading at all leaves it empty.
            if ((Cfg.mode(Sn.RAD) & DisplayMode.READING) != 0) {
                try {
                    o.a = vehicles(rad.getRadarInfo());
                } catch (e) {
                }
            }
            // Only this device's own battery: a radar that is also a light never gets another
            // light's. When the radar gives none, the light network is asked for the light that
            // is this very unit (same serial number).
            if (o.id.length() > 0) {
                if (battDue || mAntNo[1] != no) {
                    mAntSt[1] = antBatt(rad, 1);
                    mAntNo[1] = no;
                    mLightSt = (mAntSt[1] == 0) ? lightOf(rad) : 0;
                }
                o.st = (mAntSt[1] > 0) ? mAntSt[1] : mLightSt;
            }
        }
        ble(Sn.RAD, o, (o.conn && no > 0) ? [no] as Array<Number> : null, true, now);
        mDgSt[1] = st;
        mDgNo[1] = no;

        // --- electronic shifting ---
        o = out[Sn.DI2];
        st = antState(mSh);
        no = st == AntPlus.DEVICE_STATE_TRACKING ? mNo : 0;
        if (info.rearDerailleurIndex != null || info.frontDerailleurIndex != null) {
            seen(Sn.DI2, now);      // a gear that does not change is still a gear
            mDgFl[2] = 1;
        } else {
            mDgFl[2] = 0;
        }
        if (st == AntPlus.DEVICE_STATE_TRACKING) {
            o.conn = true;
            if (no > 0) {
                o.id = no.toString();
            }
        } else if (fresh(Sn.DI2, now)) {
            o.conn = true;
        }
        if (o.conn) {
            if (Cfg.di2 && (!mOn[Sn.DI2] || mDgNo[Sn.DI2] != no || now - mShAt >= REG_EVERY)) {
                mShAt = now;
                mShCands = batteryIds(mSh, no, Sn.DI2);
            }
            // The real combination, when it is shown and the Edge knows the teeth of both.
            if ((Cfg.mode(Sn.DI2) & DisplayMode.READING) != 0) {
                var fs = info.frontDerailleurSize;
                var rs = info.rearDerailleurSize;
                if (fs != null && rs != null && fs > 0 && rs > 0) {
                    o.a = fs;
                    o.b = rs;
                }
            }
            // A battery only when it is the system's single one, so it can be named the main battery.
            var sh = mSh;
            var sl = mShL;
            if (no > 0 && sh != null && sl != null) {
                if (mAntNo[2] != no) {
                    sl.clear();
                    mAntNo[2] = no;
                    mAntSt[2] = 0;
                }
                if (battDue) {
                    mAntTxt[2] = "";
                    mAntSt[2] = (sl.count > 1) ? 0 : ((sl.count == 1) ? sl.only() : antBattSingle(sh));
                    mAntTxt[2] = " (batteries " + sl.count.toString() + mAntTxt[2] + ")";
                }
                o.st = mAntSt[2];
            }
        }
        // Polling a Di2 over Bluetooth can prevent shifting while the link is open. Start as soon
        // as the Edge sees the bike stopped, and cancel the attempt when it starts moving again.
        var speed = info.currentSpeed;
        var cadence = info.currentCadence;
        var stopped = speed != null && speed < 0.6 && (cadence == null || cadence == 0) && (p == null || p == 0);
        ble(Sn.DI2, o, mShCands, stopped, now);
        mDgSt[2] = st;
        mDgNo[2] = no;
        if (info.frontDerailleurSize != null && info.rearDerailleurSize != null) {
            mDgFl[2] += 2;
        }

        // --- heart rate strap ---
        o = out[Sn.HR];
        var hr = info.currentHeartRate;
        if (hr != null) {
            seen(Sn.HR, now);
        }
        if (fresh(Sn.HR, now)) {
            o.conn = true;
            o.a = hr;
            if (!mOn[Sn.HR] || now - mHrAt >= REG_EVERY) {
                mHrAt = now;
                straps();
            }
            o.id = mHrOne;
        }
        ble(Sn.HR, o, (o.conn && mHrCands.size() > 0) ? mHrCands : null, true, now);
        mDgFl[3] = (hr != null) ? 1 : 0;

        for (var t = 0; t < Sn.N; t++) {
            mOn[t] = out[t].conn;
        }
    }

    //! The log line of a sensor type when it changed, else null. No reading goes in it (watts and
    //! beats change every second): only how the sensor was seen, which one it is, its battery
    //! sources with what each gave, and what is handed on to be drawn.
    hidden function line(t as Number) as String? {
        var out = mOut;
        if (out == null) {
            return null;
        }
        var o = out[t];
        var s = NAMES[t] + (o.conn ? " on id=" : " off");
        if (o.conn) {
            s += (o.id.length() > 0) ? o.id : "?";
        }
        if (t == Sn.HR) {
            s += " | heart rate " + (((mDgFl[t] & 1) != 0) ? "yes" : "no");
            if (mHrTxt.length() > 0) {
                s += ", straps " + mHrTxt;
            }
            s += " | battery: ";
        } else {
            var st = mDgSt[t];
            s += " | ant " + ((st >= 0 && st < STATES.size()) ? STATES[st] : st.toString());
            if (mDgNo[t] > 0) {
                s += "#" + mDgNo[t].toString();
            }
            if (t == Sn.PWR) {
                s += ", power " + (((mDgFl[t] & 1) != 0) ? "yes" : "no");
            } else if (t == Sn.DI2) {
                s += ", gear " + (((mDgFl[t] & 1) != 0) ? "yes" : "no");
                s += ", teeth " + (((mDgFl[t] & 2) != 0) ? "yes" : "no");
            }
            s += " | battery: ant ";
            s += (o.conn && mDgNo[t] > 0 && st == AntPlus.DEVICE_STATE_TRACKING) ? mAntSt[t].toString() + mAntTxt[t] : "-";
            if (t == Sn.RAD && mLightTxt.length() > 0) {
                s += ", light " + mLightSt.toString() + " " + mLightTxt;
            }
            s += ", ";
        }
        s += "ble " + bleTxt(t, o.conn, mDgC[t]) + " -> ";
        s += (o.pct >= 0) ? o.pct.toString() + "%" : ((o.st > 0) ? "state " + o.st.toString() : "none");
        if (s.equals(mWas[t])) {
            return null;
        }
        mWas[t] = s;
        return s;
    }

    //! The Bluetooth battery of a sensor type for the log: its level and the sensor it was read
    //! from, or why there is none.
    hidden function bleTxt(job as Number, conn as Boolean, cands as Array<Number>?) as String {
        if (!((job == Sn.DI2) ? Cfg.di2 : Cfg.ble)) {
            return "off in the settings";
        }
        if (cands == null) {
            return conn ? "not asked (no sensor number or Bluetooth name)" : "-";
        }
        var b = mBle;
        if (b == null) {
            return "-";
        }
        if (b.pct(job) >= 0) {
            return b.pct(job).toString() + "% from " + b.sourceId(job);
        }
        return b.status(job);
    }

    //! The Bluetooth reader's turn, after poll(), and the log lines of what changed. Not called
    //! from inside poll(): those go several functions deep, poll() itself is big and the
    //! Connect IQ stack is small, so they start from compute().
    function tick(now as Number) as Void {
        var b = mBle;
        if (b != null) {
            b.tick(now);
        }
        for (var t = 0; t < Sn.N; t++) {
            var m = line(t);
            if (m != null) {
                Log.p(m);
            }
        }
    }

    hidden function seen(t as Number, now as Number) as Void {
        mSeen[t] = now;
        mHas[t] = true;
    }

    hidden function fresh(t as Number, now as Number) as Boolean {
        return mHas[t] && now - mSeen[t] < GRACE;
    }

    //! State of one of the Edge's ANT+ channels (AntPlus.DEVICE_STATE_*), -1 when it cannot be
    //! asked. The number of the sensor it tracks is left in mNo.
    hidden function antState(d as AntPlus.Device?) as Number {
        mNo = 0;
        if (d == null) {
            return -1;
        }
        try {
            var s = d.getDeviceState();
            var n = s.deviceNumber;
            if (n != null) {
                mNo = n;
            }
            var st = s.state;
            return (st != null) ? st as Number : -1;
        } catch (e) {
            return -1;
        }
    }

    //! Battery state of one component (1 new .. 5 critical), 0 when it gives none.
    (:typecheck(false))
    hidden function battOf(d as AntPlus.Device, ident as Number?) as Number {
        try {
            var b = d.getBatteryStatus(ident);
            if (b != null) {
                var s = b.batteryStatus;
                if (s != null && s >= 1 && s <= 5) {
                    return s;
                }
            }
        } catch (e) {
        }
        return 0;
    }

    //! Battery state of the device: the worst of its components (both pedals of a power meter).
    //! What each component said is kept in mAntTxt[k] for the log.
    hidden function antBatt(d as AntPlus.Device, k as Number) as Number {
        var worst = 0;
        var txt = "";
        try {
            var ids = d.getComponentIdentifiers();
            if (ids != null) {
                for (var i = 0; i < ids.size() && i < 8; i++) {
                    var s = battOf(d, ids[i]);
                    txt += " c" + ids[i].toString() + "=" + s.toString();
                    if (s > worst) {
                        worst = s;
                    }
                }
            }
        } catch (e) {
            txt += " components unavailable";
        }
        if (worst == 0) {
            worst = battOf(d, null);
            txt += " single=" + worst.toString();
        }
        mAntTxt[k] = " (" + txt.substring(1, txt.length()) + ")";
        return worst;
    }

    //! Battery state of the device when exactly one battery reports, else 0.
    hidden function antBattSingle(d as AntPlus.Device) as Number {
        var found = 0;
        var n = 0;
        var txt = "";
        try {
            var ids = d.getComponentIdentifiers();
            if (ids != null) {
                for (var i = 0; i < ids.size() && i < 8; i++) {
                    var s = battOf(d, ids[i]);
                    txt += " c" + ids[i].toString() + "=" + s.toString();
                    if (s > 0) {
                        found = s;
                        n++;
                    }
                }
            }
            if (n == 0) {
                found = battOf(d, null);
                n = (found > 0) ? 1 : 0;
                txt += " single=" + found.toString();
            }
        } catch (e) {
            txt += " error";
        }
        mAntTxt[2] = txt;
        return (n == 1) ? found : 0;
    }

    //! Battery state of the light of the Edge's light network that is this radar itself, 0 when
    //! there is none: a light counts only when its serial number is the radar's.
    (:typecheck(false))
    hidden function lightOf(rad as AntPlus.BikeRadar) as Number {
        var st = 0;
        try {
            var rs = serialOf(rad);
            if (rs == 0) {
                mLightTxt = "(radar gives no serial number)";
                return 0;
            }
            var ln = mLight;
            if (ln == null) {
                ln = new AntPlus.LightNetwork(null);        // only read from, never told anything
                mLight = ln;
            }
            var lights = ln.getBikeLights();
            if (lights == null) {
                mLightTxt = "(network " + ln.getNetworkState().toString() + ", radar serial " + rs.toString() + ")";
                return 0;
            }
            var txt = "";
            for (var i = 0; i < lights.size() && i < 8; i++) {
                var id = lights[i].identifier;
                var pi = ln.getProductInfo(id);
                var sn = (pi != null && pi.serial != null) ? pi.serial : 0;
                txt += " " + id.toString() + ":" + sn.toString();
                if (sn == rs && st == 0) {
                    var b = ln.getBatteryStatus(id);
                    var v = (b != null) ? b.batteryStatus : null;
                    st = (v != null && v >= 1 && v <= 5) ? v : 0;
                    txt += "=radar";
                }
            }
            mLightTxt = "(radar serial " + rs.toString() + ", lights" + txt + ")";
        } catch (e) {
            mLightTxt = "(error)";
            st = 0;
        }
        return st;
    }

    //! Vehicles in a radar reading: its targets that are a threat. Null when there is no reading.
    function vehicles(list as Array<AntPlus.RadarTarget>?) as Number? {
        if (list == null) {
            return null;
        }
        var c = 0;
        for (var i = 0; i < list.size(); i++) {
            var tg = list[i];
            if (tg != null && tg.threat != AntPlus.THREAT_LEVEL_NO_THREAT) {
                c++;
            }
        }
        return c;
    }

    //! The heart rate straps registered on the Edge and enabled. The activity does not say which
    //! one is sending: with a single one it is that one; with several, the one that answers over
    //! Bluetooth with a registered number.
    hidden function straps() as Void {
        var cands = [] as Array<Number>;
        var n = 0;
        var one = "";
        mHrTxt = "";        // put together in place: no more locals here than before
        try {
            var it = Sensor.getRegisteredSensors(Sensor.SENSOR_HEARTRATE);
            var si = it.next();
            while (si != null && n < 6) {
                if (si.enabled) {
                    n++;
                    var no = 0;
                    var d = si.data;
                    // Only straps the Edge has over ANT+: a Bluetooth link of its own is left alone.
                    if (d != null && si.technology == Sensor.SENSOR_TECHNOLOGY_ANT) {
                        var v = d[:antSerialNumber];
                        if (v instanceof Lang.Number && v > 0) {
                            no = v;
                        }
                    }
                    if (no > 0) {
                        cands.add(no);
                        one = no.toString();
                    } else {
                        one = "n:" + si.name;
                    }
                    if (n > 1) {
                        mHrTxt += "; ";
                    }
                    mHrTxt += si.name;
                    mHrTxt += (si.technology == Sensor.SENSOR_TECHNOLOGY_ANT) ? " (ant#" + no.toString() + ")" : " (bluetooth: its battery is not read, the Edge's own link is left alone)";
                }
                si = it.next();
            }
        } catch (e) {
            Log.p("straps: " + e.getErrorMessage());
        }
        if (n == 0) {
            mHrTxt = "none enabled";
        }
        var id = (n == 1) ? one : "";
        if (!id.equals(mHrOne) || cands.size() != mHrCands.size()) {
            Log.p("straps enabled=" + n.toString() + " ant=" + cands.toString());
        }
        mHrCands = cands;
        mHrOne = id;
    }

    //! The tracked number takes priority. The optional second number is that unit's product
    //! serial. Without tracking, consult the registration only for a single enabled ANT+ sensor.
    hidden function batteryIds(device as AntPlus.Device?, no as Number, job as Number) as Array<Number> {
        if (no > 0) {
            var serial = device != null ? serialOf(device) : 0;
            return serial > 0 && serial != no ? [no, serial] as Array<Number> : [no] as Array<Number>;
        }
        var id = 0;
        var found = false;
        try {
            var it = Sensor.getRegisteredSensors(job == Sn.PWR ? Sensor.SENSOR_BIKEPOWER : null);
            var si = it.next();
            while (si != null) {
                var name = si.name;
                if (si.enabled && (job == Sn.PWR || (si.type != Sensor.SENSOR_BIKEPOWER && name != null && (BleName.rd(name) || name.toUpper().find("DI2") != null)))) {
                    if (found) {
                        return [] as Array<Number>;
                    }
                    found = true;
                    var data = si.data;
                    if (data != null && si.technology == Sensor.SENSOR_TECHNOLOGY_ANT) {
                        var v = data[:antSerialNumber];
                        if (v instanceof Lang.Number && v > 0) {
                            id = v;
                        }
                    }
                }
                si = it.next();
            }
        } catch (e) {
            return [] as Array<Number>;
        }
        return id > 0 ? [id] as Array<Number> : [] as Array<Number>;
    }

    //! Serial number an ANT+ device reports, 0 when it gives none.
    (:typecheck(false))
    hidden function serialOf(d as AntPlus.Device) as Number {
        try {
            var pi = d.getProductInfo(null);
            if (pi != null) {
                var sn = pi.serial;
                if (sn instanceof Lang.Number && sn > 0) {
                    return sn;
                }
            }
        } catch (e) {
        }
        return 0;
    }

    //! For the log: what the Edge has registered. It tells, on the device, which numbers the
    //! Bluetooth names have to carry.
    hidden function registered() as Void {
        try {
            var it = Sensor.getRegisteredSensors(null);
            var si = it.next();
            var n = 0;
            while (si != null && n < 16) {
                n++;
                var d = si.data;
                var v = (d != null) ? d[:antSerialNumber] : null;
                var vs = (v instanceof Lang.Number) ? v.toString() : "-";
                Log.p("reg " + si.name + " type=" + si.type.toString() + " tech=" + si.technology.toString() + " on=" + si.enabled.toString() + " ant=" + vs);
                si = it.next();
            }
        } catch (e) {
            Log.p("reg: " + e.getErrorMessage());
        }
    }

    //! Read for the current sensor when there is a number or a configured Bluetooth name.
    //! `look` allows a new attempt now; a previously verified level can still be used when paused.
    hidden function ble(job as Number, o as Live, cands as Array<Number>?, look as Boolean, now as Number) as Void {
        var b = mBle;
        var name = job == Sn.DI2 ? Cfg.di2Name : (job == Sn.PWR ? Cfg.powerName : "");
        if (!o.conn || cands == null || (cands.size() == 0 && name.length() == 0) || !(job == Sn.DI2 ? Cfg.di2 : Cfg.ble)) {
            mDgC[job] = null;
            if (b != null) {
                b.drop(job, now);
            }
            return;
        }
        if (b == null) {
            b = new BleBattery();
            mBle = b;
        }
        mDgC[job] = cands;
        b.need(job, cands, name, look, now);
        var id = b.sourceId(job);
        if (b.pct(job) >= 0 && (o.id.length() == 0 || o.id.equals(id))) {
            o.id = id;
            o.pct = b.pct(job);
        }
    }
}
