import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Test;

// ---- compute: start ----
(:test)
function testStartTurnsScanOn(logger as Test.Logger) as Boolean {
    var spy = new Spy();
    var d = new $.Arc.Discovering(3, spy.method(:scan), spy.method(:find), spy.method(:toPair));
    var r = d.compute(Activity.getActivityInfo());
    return (r as String).equals("Scanning") && spy.scanCalls == 1 && spy.lastScan;
}

// ---- compute: countdown decrements ----
(:test)
function testCountsDownAfterStart(logger as Test.Logger) as Boolean {
    var spy = new Spy();
    var d = new $.Arc.Discovering(2, spy.method(:scan), spy.method(:find), spy.method(:toPair));
    d.compute(Activity.getActivityInfo());
    var a = d.compute(Activity.getActivityInfo()) as String;
    var b = d.compute(Activity.getActivityInfo()) as String;
    return a.equals("2") && b.equals("1");
}

// ---- compute: at 0 turns scan off and returns Timeout ----
(:test)
function testAtZeroStopsScan(logger as Test.Logger) as Boolean {
    var spy = new Spy();
    var d = new $.Arc.Discovering(0, spy.method(:scan), spy.method(:find), spy.method(:toPair));
    d.compute(Activity.getActivityInfo());
    var r = d.compute(Activity.getActivityInfo()) as String;
    return r.equals("Timeout") && spy.scanCalls == 2 && !spy.lastScan;
}

// ---- compute: negative stays Timeout without touching scan ----
(:test)
function testNegativeStaysTimeout(logger as Test.Logger) as Boolean {
    var spy = new Spy();
    var d = new $.Arc.Discovering(-1, spy.method(:scan), spy.method(:find), spy.method(:toPair));
    d.compute(Activity.getActivityInfo());
    var r = d.compute(Activity.getActivityInfo()) as String;
    return r.equals("Timeout") && spy.scanCalls == 1;
}

// ---- on: ScanResults not found -> self ----
(:test)
function testOnScanResultsMissKeepsSelf(logger as Test.Logger) as Boolean {
    var spy = new Spy();
    var d = new $.Arc.Discovering(3, spy.method(:scan), spy.method(:find), spy.method(:toPair));
    return d.on(new $.Arc.ScanResults(null as BluetoothLowEnergy.Iterator)) == d;
}

// ---- on: ScanResults found -> toPair phase ----
(:test)
function testOnScanResultsHitTransitions(logger as Test.Logger) as Boolean {
    var spy = new Spy();
    spy.found = true;
    var d = new $.Arc.Discovering(3, spy.method(:scan), spy.method(:find), spy.method(:toPair));
    return d.on(new $.Arc.ScanResults(null as BluetoothLowEnergy.Iterator)) == spy.nextPhase;
}

// ---- on: ScanStateChange -> self ----
(:test)
function testOnScanStateChangeKeepsSelf(logger as Test.Logger) as Boolean {
    var spy = new Spy();
    var d = new $.Arc.Discovering(3, spy.method(:scan), spy.method(:find), spy.method(:toPair));
    return d.on(new $.Arc.ScanStateChange(BluetoothLowEnergy.SCAN_STATE_SCANNING, BluetoothLowEnergy.STATUS_SUCCESS)) == d;
}

// ---- on: ProfileRegister -> self ----
(:test)
function testOnProfileRegisterKeepsSelf(logger as Test.Logger) as Boolean {
    var spy = new Spy();
    var d = new $.Arc.Discovering(3, spy.method(:scan), spy.method(:find), spy.method(:toPair));
    return d.on(new $.Arc.ProfileRegister(null as BluetoothLowEnergy.Uuid, BluetoothLowEnergy.STATUS_SUCCESS)) == d;
}

// ---- on: unhandled event throws ----
(:test)
function testOnUnknownEventThrows(logger as Test.Logger) as Boolean {
    var spy = new Spy();
    var d = new $.Arc.Discovering(3, spy.method(:scan), spy.method(:find), spy.method(:toPair));
    try {
        d.on(new $.Arc.CharacteristicWrite(null as BluetoothLowEnergy.Characteristic, BluetoothLowEnergy.STATUS_SUCCESS));
        return false;
    } catch (e) {
        return true;
    }
}

class Spy {
    var scanCalls as Number;
    var lastScan as Boolean;
    var found as Boolean;
    var nextPhase as $.Arc.Phase;

    function initialize() {
        scanCalls = 0;
        lastScan = false;
        found = false;
        nextPhase = new $.Arc.Phase();
    }

    function scan(on as Boolean) as Void {
        scanCalls += 1;
        lastScan = on;
    }

    function find(it as Iterator) as ScanResult? {
        return found ? "hit" as ScanResult : null;
    }

    function toPair(r as ScanResult) as $.Arc.Phase {
        return nextPhase;
    }
}
