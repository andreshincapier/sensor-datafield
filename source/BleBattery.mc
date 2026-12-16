import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.System;

//! Bluetooth callbacks. They only note what happened: every Bluetooth call is made later from
//! compute() (BleBattery.tick), never from inside a callback. Pairing from the scan callback is a
//! known way to crash the Connect IQ virtual machine.
class BleLink extends BluetoothLowEnergy.BleDelegate {
    hidden var mOwner as BleBattery;

    function initialize(owner as BleBattery) {
        BleDelegate.initialize();
        mOwner = owner;
    }

    function onScanResults(scanResults as BluetoothLowEnergy.Iterator) as Void {
        mOwner.scanned(scanResults);
    }

    function onConnectedStateChanged(device as BluetoothLowEnergy.Device, state as BluetoothLowEnergy.ConnectionState) as Void {
        mOwner.linked(device, state == BluetoothLowEnergy.CONNECTION_STATE_CONNECTED);
    }

    function onCharacteristicRead(characteristic as BluetoothLowEnergy.Characteristic, status as BluetoothLowEnergy.Status, value as ByteArray) as Void {
        mOwner.readDone(characteristic.getUuid(), status == BluetoothLowEnergy.STATUS_SUCCESS, value);
    }
}

//! Reads the real battery level (Battery Service 0x180F, characteristic 0x2A19) of the sensors
//! that publish it over Bluetooth: a percentage, where ANT+ only gives "good" or "low".
//! One job per sensor type (Sn.PWR, Sn.RAD, Sn.DI2, Sn.HR).
//!
//! One sensor at a time: scan, connect to the right advertiser, read one value, disconnect.
//! The advertised number or a configured exact name identifies the device. Shimano units with
//! only a model in the advertisement are tried only if unambiguous for their sensor type and
//! their serial number agrees with the Edge's sensor. Di2 and Cycling Power are separate jobs.
//!
//! The connection is this app's own and short: making or closing it says nothing about the
//! sensor's ANT+ link with the Edge, and the Edge's pairings are not touched.
//! Attempts are spaced out: the first a few seconds after it is asked for, the next ones after
//! 1, 2, 5 and 10 minutes, then at the refresh interval; a level that was read is read again
//! every half hour (the Di2's every two hours).
class BleBattery {
    const IDLE = 0;
    const SCAN = 1;
    const PAIR = 2;
    const CHECK = 3;
    const READ = 4;

    const FIRST = 8000;         // after the sensor connects
    const SCAN_MAX = 14000;
    const SETTLE = 4000;        // with several sensors to tell apart, listen this long before choosing
    const SETTLE_ANY = 7000;    // and this long before taking a Shimano unit that does not say which it is
    const PAIR_MAX = 15000;
    const READ_MAX = 8000;
    const REST = 3000;          // between two attempts
    const SHIMANO = 1098;       // Shimano's Bluetooth company identifier

    hidden var mWant as Array<Boolean>;
    hidden var mHold as Array<Boolean>;             // wanted, but not to be touched for now
    hidden var mCands as Array<Array<Number> >;      // ANT numbers and product-serial aliases
    hidden var mWantedName as Array<String>;        // optional explicit name of the sensor to look for
    hidden var mPct as Array<Number>;               // last level read, -1 none
    hidden var mOf as Array<String>;                // the sensor it was read from, empty when none
    hidden var mAt as Array<Number>;                // when
    hidden var mNext as Array<Number>;              // earliest time of the next attempt
    hidden var mTries as Array<Number>;             // failed attempts in a row
    hidden var mStat as Array<String>;              // how the last attempt went (for the log)

    hidden var mState as Number = 0;
    hidden var mJob as Number = -1;
    hidden var mSince as Number = 0;
    hidden var mUntil as Number = 0;
    hidden var mRest as Number = 0;
    hidden var mReady as Boolean = false;
    hidden var mReadyInfo as Boolean = false;
    hidden var mLink as BleLink?;
    hidden var mSvc as BluetoothLowEnergy.Uuid?;        // battery service and its level
    hidden var mChr as BluetoothLowEnergy.Uuid?;
    hidden var mInfoSvc as BluetoothLowEnergy.Uuid?;    // device information and its serial number
    hidden var mInfoChr as BluetoothLowEnergy.Uuid?;
    hidden var mShAdv as BluetoothLowEnergy.Uuid?;      // what Shimano units advertise
    hidden var mShSvc as BluetoothLowEnergy.Uuid?;
    hidden var mCps as BluetoothLowEnergy.Uuid?;        // the power service: a Shimano unit offering it is a power meter

    hidden var mHit as BluetoothLowEnergy.ScanResult?;  // the advertiser to connect to, from the latest scan callback
    hidden var mHitNo as Number = 0;                    // verified number or BleName.EXACT; 0 still needs its serial checked
    hidden var mHitName as String = "";                 // the name it advertises (for the log)
    hidden var mHitFresh as Boolean = false;            // seen since the last tick
    hidden var mRank as Number = 0;                     // company (1), Shimano model (2), verified ID (3)
    hidden var mAmbiguous as Boolean = false;           // distinct devices with the same best rank
    hidden var mNames as Array<String>;                 // names heard in this scan (for the log)
    hidden var mDev as BluetoothLowEnergy.Device?;
    hidden var mStray as BluetoothLowEnergy.Device?;    // connected when no attempt was waiting for it
    hidden var mUp as Number = 0;                       // 0 waiting, 1 connected, 2 lost or refused
    hidden var mRead as Number = -2;                    // -2 waiting, -1 failed, else the level
    hidden var mGot as Boolean = false;                 // the serial number arrived (or failed to)
    hidden var mBytes as ByteArray?;

    function initialize() {
        mWant = [false, false, false, false] as Array<Boolean>;
        mHold = [false, false, false, false] as Array<Boolean>;
        mCands = [[] as Array<Number>, [] as Array<Number>, [] as Array<Number>, [] as Array<Number>] as Array<Array<Number> >;
        mWantedName = ["", "", "", ""] as Array<String>;
        mPct = [-1, -1, -1, -1] as Array<Number>;
        mOf = ["", "", "", ""] as Array<String>;
        mAt = [0, 0, 0, 0] as Array<Number>;
        mNext = [0, 0, 0, 0] as Array<Number>;
        mTries = [0, 0, 0, 0] as Array<Number>;
        mStat = ["not tried yet", "not tried yet", "not tried yet", "not tried yet"] as Array<String>;
        mNames = [] as Array<String>;
    }

    //! How long a level is good for before it is read again.
    hidden function refresh(job as Number) as Number {
        return (job == Sn.DI2) ? 7200000 : 1800000;
    }

    //! How old a level may get before it stops being shown as the current one.
    hidden function maxAge(job as Number) as Number {
        return (job == Sn.DI2) ? 21600000 : 3600000;
    }

    // --- what the source asks for ---------------------------------------------------------------

    //! Bind the attempt and the cache to the current target, including while a Di2 job is paused.
    function need(job as Number, cands as Array<Number>, name as String, allowed as Boolean, now as Number) as Void {
        var changed = !name.equals(mWantedName[job]) || !same(mCands[job], cands);
        if (changed) {
            if (mJob == job) {
                finish(now, false, "changed");
            }
            mPct[job] = -1;
            mOf[job] = "";
            mStat[job] = "not tried yet";
            mCands[job] = cands;
            mWantedName[job] = name;
        }
        if (changed || !mWant[job]) {
            mTries[job] = 0;
            if (mPct[job] < 0 || mNext[job] < now) {
                mNext[job] = now + (job == Sn.DI2 ? 0 : FIRST);
            }
        }
        mWant[job] = true;
        mHold[job] = !allowed;
        if (!allowed && mJob == job) {
            var tries = mTries[job];
            finish(now, false, "moving");
            mTries[job] = tries;
            mNext[job] = now + REST;
        }
    }

    //! The sensor of this job is not connected or cannot be identified: stop looking for it.
    //! A level already read stays.
    function drop(job as Number, now as Number) as Void {
        mHold[job] = false;
        if (!mWant[job]) {
            return;
        }
        mWant[job] = false;
        if (mJob == job && mState != IDLE) {
            finish(now, false, "gone");
            mTries[job] = 0;        // not its fault
            mNext[job] = now + FIRST;
        }
    }

    //! Last level read for this job, -1 none.
    function pct(job as Number) as Number {
        return mPct[job];
    }

    //! Identity attached to the last verified level.
    function sourceId(job as Number) as String {
        return mOf[job];
    }

    //! Why this job has no level now, in short: "not tried yet", "last try failed: not heard"...
    function status(job as Number) as String {
        if (mHold[job]) {
            return "waiting for the bike to stop";
        }
        if (mJob == job) {
            return mState == SCAN ? "scanning" : "connecting/reading";
        }
        var w = mStat[job];
        if (w.equals("not tried yet")) {
            return w;
        }
        if (w.equals("ok")) {
            return "read before, no current level";
        }
        var c = w.find(":");
        return "last try failed: " + ((c != null) ? w.substring(0, c) : w);
    }

    //! Let go of the radio.
    function stop() as Void {
        for (var j = 0; j < Sn.N; j++) {
            mWant[j] = false;
            mHold[j] = false;
        }
        if (mState != IDLE) {
            finish(0, false, "stop");
        }
    }

    // --- the state machine, once a second from compute() -----------------------------------------

    function tick(now as Number) as Void {
        var stray = mStray;
        if (stray != null) {
            // a connection that came up after its attempt was given up: close it
            mStray = null;
            try {
                BluetoothLowEnergy.unpairDevice(stray);
            } catch (e) {
            }
        }
        for (var j = 0; j < Sn.N; j++) {
            if (mPct[j] >= 0 && now - mAt[j] > maxAge(j)) {
                mPct[j] = -1;       // too old to pass for the current level
            }
        }
        if (mState == IDLE) {
            if (now < mRest) {
                return;
            }
            for (var j = 0; j < Sn.N; j++) {
                if (mWant[j] && !mHold[j] && now >= mNext[j]) {
                    begin(j, now);
                    return;
                }
            }
        } else if (mState == SCAN) {
            var hit = mHit;
            var heard = now - mSince;
            if (hit != null && heard >= (mRank == 1 ? SETTLE_ANY : SETTLE)) {
                if (mAmbiguous) {
                    finish(now, false, "several devices match");
                } else if (mHitFresh) {
                    pair(hit, now);
                }
            }
            if (mState == SCAN && now >= mUntil) {
                finish(now, false, "not heard: " + mNames.toString());
            }
            mHitFresh = false;
        } else if (mState == PAIR) {
            if (mUp == 1) {
                if (mHitNo == 0) {
                    check(now);
                } else {
                    ask(now);
                }
            } else if (mUp == 2 || now >= mUntil) {
                finish(now, false, (mUp == 2) ? "refused" : "no answer");
            }
        } else if (mState == CHECK) {
            if (mGot) {
                var b = mBytes;
                var no = (b != null) ? BleName.serial(b, mCands[mJob]) : 0;
                if (no != 0) {
                    mHitNo = no;
                    ask(now);
                } else {
                    // not the Edge's own unit (or it will not say): no reason to try again soon
                    mTries[mJob] = 4;
                    finish(now, false, "serial does not match (" + BleName.tail(b) + " vs " + mCands[mJob].toString() + ")");
                }
            } else if (mUp == 2 || now >= mUntil) {
                finish(now, false, "no serial");
            }
        } else if (mState == READ) {
            if (mRead >= 0) {
                mPct[mJob] = mRead;
                var ids = mCands[mJob];
                if (mHitNo == BleName.EXACT && ids.size() == 0) {
                    mOf[mJob] = "ble:" + mWantedName[mJob].toUpper();
                } else if (mJob == Sn.PWR || mJob == Sn.DI2) {
                    mOf[mJob] = ids[0].toString();     // both numbers describe the same device
                } else {
                    mOf[mJob] = mHitNo.toString();
                }
                mAt[mJob] = now;
                finish(now, true, mRead.toString() + "% of " + mOf[mJob]);
            } else if (mRead == -1 || mUp == 2 || now >= mUntil) {
                finish(now, false, "read failed");
            }
        }
    }

    hidden function begin(job as Number, now as Number) as Void {
        mJob = job;
        mHit = null;
        mHitNo = 0;
        mHitName = "";
        mHitFresh = false;
        mRank = 0;
        mAmbiguous = false;
        mNames = [] as Array<String>;
        mDev = null;
        mUp = 0;
        mRead = -2;
        mGot = false;
        mBytes = null;
        try {
            if (!mReady) {
                var svc = BluetoothLowEnergy.stringToUuid("0000180F-0000-1000-8000-00805F9B34FB");
                var chr = BluetoothLowEnergy.stringToUuid("00002A19-0000-1000-8000-00805F9B34FB");
                mSvc = svc;
                mChr = chr;
                var link = new BleLink(self);
                mLink = link;
                BluetoothLowEnergy.setDelegate(link);
                BluetoothLowEnergy.registerProfile({
                    :uuid => svc,
                    :characteristics => [{:uuid => chr, :descriptors => [BluetoothLowEnergy.cccdUuid()]}]
                });
                mReady = true;
            }
            if ((job == Sn.DI2 || job == Sn.PWR) && !mReadyInfo) {
                var isvc = BluetoothLowEnergy.stringToUuid("0000180A-0000-1000-8000-00805F9B34FB");
                var ichr = BluetoothLowEnergy.stringToUuid("00002A25-0000-1000-8000-00805F9B34FB");
                mInfoSvc = isvc;
                mInfoChr = ichr;
                mShAdv = BluetoothLowEnergy.stringToUuid("000018FF-5348-494D-414E-4F5F424C4500");
                mShSvc = BluetoothLowEnergy.stringToUuid("000018EF-5348-494D-414E-4F5F424C4500");
                mCps = BluetoothLowEnergy.stringToUuid("00001818-0000-1000-8000-00805F9B34FB");
                BluetoothLowEnergy.registerProfile({
                    :uuid => isvc,
                    :characteristics => [{:uuid => ichr, :descriptors => [] as Array<BluetoothLowEnergy.Uuid>}]
                });
                mReadyInfo = true;
            }
            radioScan(true);
            mState = SCAN;
            mSince = now;
            mUntil = now + SCAN_MAX;
            var name = mWantedName[job];
            Log.p("BLE" + job.toString() + " scan for " + (name.length() > 0 ? "'" + name + "'" : mCands[job].toString()));
        } catch (e) {
            mState = SCAN;      // so finish() books the failure against this job
            finish(now, false, "scan: " + e.getErrorMessage());
        }
    }

    hidden function pair(hit as BluetoothLowEnergy.ScanResult, now as Number) as Void {
        try {
            mUp = 0;
            mState = PAIR;
            mUntil = now + PAIR_MAX;
            mDev = BluetoothLowEnergy.pairDevice(hit);
            if (mDev == null) {
                finish(now, false, "refused");
            } else {
                radioScan(false);
                Log.p("BLE" + mJob.toString() + " connect '" + mHitName + "'");
            }
        } catch (e) {
            finish(now, false, "pair: " + e.getErrorMessage());
        }
    }

    hidden function chr(svcId as BluetoothLowEnergy.Uuid?, chrId as BluetoothLowEnergy.Uuid?) as BluetoothLowEnergy.Characteristic? {
        var dev = mDev;
        if (dev != null && svcId != null && chrId != null) {
            var svc = dev.getService(svcId);
            if (svc != null) {
                return svc.getCharacteristic(chrId);
            }
        }
        return null;
    }

    //! Connected to a unit that did not say which it is: ask for its serial number.
    hidden function check(now as Number) as Void {
        try {
            var c = chr(mInfoSvc, mInfoChr);
            if (c == null) {
                mTries[mJob] = 4;
                finish(now, false, "no serial number");
                return;
            }
            mGot = false;
            mBytes = null;
            mState = CHECK;
            mUntil = now + READ_MAX;
            c.requestRead();
        } catch (e) {
            finish(now, false, "serial: " + e.getErrorMessage());
        }
    }

    hidden function ask(now as Number) as Void {
        try {
            var c = chr(mSvc, mChr);
            if (c == null) {
                // It does not publish its battery over Bluetooth: no point in asking again soon.
                mTries[mJob] = 4;
                finish(now, false, "no battery service");
                return;
            }
            mRead = -2;
            mState = READ;
            mUntil = now + READ_MAX;
            c.requestRead();
        } catch (e) {
            finish(now, false, "read: " + e.getErrorMessage());
        }
    }

    //! End of an attempt, good or bad: radio quiet, our own connection closed, next one booked.
    hidden function finish(now as Number, ok as Boolean, why as String) as Void {
        var job = mJob;
        mState = IDLE;
        mJob = -1;
        mRest = now + REST;
        try {
            radioScan(false);
        } catch (e) {
        }
        var dev = mDev;
        if (dev != null) {
            try {
                BluetoothLowEnergy.unpairDevice(dev);       // only the connection this app made
            } catch (e) {
            }
        }
        mDev = null;
        mHit = null;
        if (job >= 0) {
            if (ok) {
                mTries[job] = 0;
                mNext[job] = now + refresh(job);
            } else {
                var n = mTries[job] + 1;
                mTries[job] = n;
                mNext[job] = now + ((n == 1) ? 60000 : ((n == 2) ? 120000 : ((n == 3) ? 300000 : ((n == 4) ? 600000 : refresh(job)))));
            }
            Log.p("BLE" + job.toString() + (ok ? " ok " : " failed (") + why + (ok ? "" : ")"));
            mStat[job] = ok ? "ok" : why;       // shortened when asked for: this is the deepest point of the reader
        }
    }

    hidden function radioScan(on as Boolean) as Void {
        BluetoothLowEnergy.setScanState(on ? BluetoothLowEnergy.SCAN_STATE_SCANNING : BluetoothLowEnergy.SCAN_STATE_OFF);
    }

    //! What an advertiser is to the current Shimano job (Sn.DI2 or Sn.PWR): 2 a Shimano rear
    //! derailleur or power meter by its model name, 1 another Shimano advertiser of the right
    //! kind (offers the power service for Sn.PWR, does not offer it for Sn.DI2), 0 anything else.
    hidden function shimano(r as BluetoothLowEnergy.ScanResult, name as String?) as Number {
        var isPwr = mJob == Sn.PWR;
        if (name != null) {
            if (BleName.pm(name)) {
                return isPwr ? 2 : 0;
            }
            if (BleName.rd(name)) {
                return isPwr ? 0 : 2;
            }
        }
        var sh = false;
        var hasCps = false;
        try {
            var md = r.getManufacturerSpecificData(SHIMANO) as ByteArray?;
            sh = md != null && md.size() > 0;
            var adv = mShAdv;
            var svc = mShSvc;
            var cps = mCps;
            var it = r.getServiceUuids();
            var u = it.next();
            var n = 0;
            while (u != null && n < 8) {
                n++;
                if (u instanceof BluetoothLowEnergy.Uuid) {
                    if (cps != null && u.equals(cps)) {
                        hasCps = true;
                    } else if ((adv != null && u.equals(adv)) || (svc != null && u.equals(svc))) {
                        sh = true;
                    }
                }
                u = it.next();
            }
        } catch (e) {
        }
        if (isPwr) {
            return (sh && hasCps) ? 1 : 0;
        }
        return (sh && !hasCps) ? 1 : 0;
    }

    // --- callbacks (through BleLink) -----------------------------------------------------------------

    function scanned(results as BluetoothLowEnergy.Iterator) as Void {
        if (mState != SCAN || mJob < 0) {
            return;
        }
        try {
            var cands = mCands[mJob];
            var wanted = mWantedName[mJob];
            var r = results.next();
            var n = 0;
            while (r != null && n < 24) {
                n++;
                if (r instanceof BluetoothLowEnergy.ScanResult) {
                    var name = r.getDeviceName();
                    var no = 0;
                    if (name != null && name.length() > 0) {
                        no = BleName.advertised(mJob, name, cands, wanted);
                        if (mNames.size() < 8 && mNames.indexOf(name) < 0) {
                            mNames.add(name);
                        }
                    }
                    var rank = no != 0 ? 3 : 0;
                    if (rank == 0 && wanted.length() == 0 && (mJob == Sn.PWR || mJob == Sn.DI2) && mRank < 3) {
                        rank = shimano(r, name);
                    }
                    if (rank > 0 && rank >= mRank) {
                        var previous = mHit;
                        if (rank > mRank) {
                            mAmbiguous = false;
                        } else if (previous != null && !r.isSameDevice(previous)) {
                            mAmbiguous = true;
                        }
                        mRank = rank;
                        mHit = r;
                        mHitNo = no;
                        mHitName = name != null ? name : "(no name)";
                        mHitFresh = true;
                    }
                }
                r = results.next();
            }
        } catch (e) {
        }
    }

    function linked(device as BluetoothLowEnergy.Device, up as Boolean) as Void {
        if (mState == PAIR || mState == CHECK || mState == READ) {
            if (up) {
                mDev = device;
                mUp = 1;
            } else {
                mUp = 2;
            }
        } else if (up) {
            mStray = device;
        }
    }

    function readDone(uuid as BluetoothLowEnergy.Uuid, ok as Boolean, value as ByteArray) as Void {
        if (mState == CHECK && uuid.equals(mInfoChr)) {
            mBytes = ok ? value : null;
            mGot = true;
        } else if (mState == READ && uuid.equals(mChr)) {
            var v = -1;
            if (ok && value.size() >= 1) {
                v = value[0] & 0xFF;
                if (v > 100) {
                    v = -1;
                }
            }
            mRead = v;
        }
    }

    hidden function same(a as Array<Number>, b as Array<Number>) as Boolean {
        if (a.size() != b.size()) {
            return false;
        }
        for (var i = 0; i < a.size(); i++) {
            if (a[i] != b[i]) {
                return false;
            }
        }
        return true;
    }
}

//! Which sensor a Bluetooth name belongs to. Sensors that speak both ANT+ and Bluetooth put their
//! ANT number in the name they advertise: in decimal ("Stages 12345", "ASSIOMA12345L") or, as
//! Wahoo does, the 16-bit number as four hexadecimal digits ("TICKR 6B3F" is 27455).
module BleName {
    const EXACT = -1;   // matched the explicitly configured Bluetooth name

    //! Match an advertised number or a configured name. Digits in a Shimano model (e.g. 9250)
    //! are not an ANT number. A known Shimano power meter is never a Di2 candidate, or vice versa.
    function advertised(job as Number, name as String, cands as Array<Number>, wanted as String) as Number {
        var shift = rd(name);
        var power = pm(name);
        if ((shift && job != Sn.DI2) || (power && job != Sn.PWR)) {
            return 0;
        }
        if (wanted.length() > 0) {
            return name.toUpper().equals(wanted.toUpper()) ? EXACT : 0;
        }
        if (shift || power) {
            var space = name.find(" ");
            return space != null ? match(name.substring(space + 1, name.length()) as String, cands) : 0;
        }
        // A generic advertisement cannot identify a Di2 by a number alone. Verify its serial.
        return job == Sn.DI2 ? 0 : match(name, cands);
    }

    //! The candidate ANT number that `name` carries, 0 when none.
    function match(name as String, cands as Array<Number>) as Number {
        var chars = name.toUpper().toCharArray();
        var n = chars.size();
        for (var c = 0; c < cands.size(); c++) {
            var full = cands[c];
            var low = full & 0xFFFF;
            var hex = low.format("%04X");
            var decLow = low.toString();
            var decFull = full.toString();
            var i = 0;
            while (i < n) {
                // the next run of letters and digits
                while (i < n && !alnum(chars[i])) {
                    i++;
                }
                var j = i;
                while (j < n && alnum(chars[j])) {
                    j++;
                }
                if (j > i) {
                    if (j - i == 4 && sub(chars, i, j).equals(hex)) {
                        return full;
                    }
                    // the runs of digits inside it
                    var k = i;
                    while (k < j) {
                        while (k < j && !digit(chars[k])) {
                            k++;
                        }
                        var m = k;
                        while (m < j && digit(chars[m])) {
                            m++;
                        }
                        if (m > k && digits(sub(chars, k, m), decLow, decFull)) {
                            return full;
                        }
                        k = m;
                    }
                }
                i = j;
            }
        }
        return 0;
    }

    //! A run of digits names the sensor when, leading zeros aside, it is its number (three digits
    //! or more), or when it is the tail (four digits or more) of a longer number.
    function digits(run as String, decLow as String, decFull as String) as Boolean {
        var z = 0;
        while (z < run.length() - 1 && (run.substring(z, z + 1) as String).equals("0")) {
            z++;
        }
        var bare = run.substring(z, run.length()) as String;
        if (bare.length() >= 3 && (bare.equals(decLow) || bare.equals(decFull))) {
            return true;
        }
        var nr = run.length();
        var nf = decFull.length();
        return nr >= 4 && nf > nr && (decFull.substring(nf - nr, nf) as String).equals(run);
    }

    //! The candidate a serial number (as read from the unit, text) belongs to, 0 when none:
    //! it says the number as a name would, or its digits are a number whose low 16 or 20 bits,
    //! the part ANT keeps, are the candidate's.
    function serial(bytes as ByteArray, cands as Array<Number>) as Number {
        var text = "";
        var num = 0l;
        var nd = 0;
        for (var i = 0; i < bytes.size() && i < 24; i++) {
            var c = bytes[i] & 0xFF;
            if (c >= 32 && c < 127) {
                text += c.toChar().toString();
            }
            if (c >= 48 && c <= 57 && nd < 17) {
                num = num * 10 + (c - 48);
                nd++;
            }
        }
        var no = match(text, cands);
        if (no != 0 || nd < 4) {
            return no;
        }
        for (var k = 0; k < cands.size(); k++) {
            var cand = cands[k];
            var mask = cand <= 0xFFFF ? 0xFFFFl : 0xFFFFFl;
            if (cand > 0 && (num & mask) == cand.toLong()) {
                return cand;
            }
        }
        return 0;
    }

    //! A Shimano rear derailleur or wireless unit by the name it advertises.
    function rd(name as String) as Boolean {
        var up = name.toUpper();
        return up.find("RDR") == 0 || up.find("RDM") == 0 || up.find("RD-R") == 0 || up.find("RD-M") == 0 || up.find("EW-WU") == 0 || up.find("EWWU") == 0;
    }

    //! A Shimano power meter by the name it advertises: "FC-R9200-P", "FC-R8100-P", "FCR9200P"...
    function pm(name as String) as Boolean {
        var up = name.toUpper();
        var start = 4;
        if (up.find("FCR") == 0 || up.find("FCM") == 0) {
            start = 3;
        } else if (up.find("FC-R") != 0 && up.find("FC-M") != 0) {
            return false;
        }
        var space = up.find(" ");
        var end = space != null ? space : up.length();
        if (end <= start + 4) {
            return false;
        }
        var suffix = up.substring(start + 4, end) as String;
        return suffix.equals("P") || suffix.equals("-P");
    }

    //! A serial number as read, for the log: how long it is and how it ends.
    function tail(bytes as ByteArray?) as String {
        if (bytes == null) {
            return "none";
        }
        var text = "";
        for (var i = 0; i < bytes.size() && i < 24; i++) {
            var c = bytes[i] & 0xFF;
            if (c >= 32 && c < 127) {
                text += c.toChar().toString();
            }
        }
        var n = text.length();
        return n.toString() + " chars, ends '" + ((n > 6) ? text.substring(n - 6, n) as String : text) + "'";
    }

    function alnum(ch as Char) as Boolean {
        var c = ch.toNumber();
        return digit(ch) || (c >= 65 && c <= 90);       // A-Z
    }

    function digit(ch as Char) as Boolean {
        var c = ch.toNumber();
        return c >= 48 && c <= 57;                      // 0-9
    }

    function sub(chars as Array<Char>, from as Number, to as Number) as String {
        var s = "";
        for (var i = from; i < to; i++) {
            s += chars[i].toString();
        }
        return s;
    }
}
