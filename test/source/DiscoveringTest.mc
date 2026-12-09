import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Test;

module DiscoveringTest {
    (:test)
    function testStartTurnsScanOn(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Discovering(
            3,
            spy.method(:scan),
            spy.method(:find),
            spy.method(:pair),
            spy.method(:toPairing)
        );
        var r = d.compute(Activity.getActivityInfo());
        return (r as String).equals("Scanning") && spy.scanCalls == 1 && spy.lastScan;
    }

    (:test)
    function testCountsDownAfterStart(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Discovering(
            2,
            spy.method(:scan),
            spy.method(:find),
            spy.method(:pair),
            spy.method(:toPairing)
        );
        d.compute(Activity.getActivityInfo());
        var a = d.compute(Activity.getActivityInfo()) as String;
        var b = d.compute(Activity.getActivityInfo()) as String;
        return a.equals("2") && b.equals("1");
    }

    (:test)
    function testAtZeroStopsScan(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Discovering(
            0,
            spy.method(:scan),
            spy.method(:find),
            spy.method(:pair),
            spy.method(:toPairing)
        );
        d.compute(Activity.getActivityInfo());
        var r = d.compute(Activity.getActivityInfo()) as String;
        return r.equals("Timeout") && spy.scanCalls == 2 && !spy.lastScan;
    }

    (:test)
    function testNegativeStaysTimeout(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Discovering(
            -1,
            spy.method(:scan),
            spy.method(:find),
            spy.method(:pair),
            spy.method(:toPairing)
        );
        d.compute(Activity.getActivityInfo());
        var r = d.compute(Activity.getActivityInfo()) as String;
        return r.equals("Timeout") && spy.scanCalls == 1;
    }

    (:test)
    function testOnScanStateChangeKeepsSelf(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Discovering(
            3,
            spy.method(:scan),
            spy.method(:find),
            spy.method(:pair),
            spy.method(:toPairing)
        );
        return (
            d.on(
                new $.Arc.ScanStateChange(
                    BluetoothLowEnergy.SCAN_STATE_SCANNING,
                    BluetoothLowEnergy.STATUS_SUCCESS
                )
            ) == d
        );
    }

    (:test)
    function testOnProfileRegisterKeepsSelf(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Discovering(
            3,
            spy.method(:scan),
            spy.method(:find),
            spy.method(:pair),
            spy.method(:toPairing)
        );
        return d.on(new $.Arc.ProfileRegister(fakeUuid(), BluetoothLowEnergy.STATUS_SUCCESS)) == d;
    }

    (:test)
    function testOnScanResultsMissKeepsSelf(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Discovering(
            3,
            spy.method(:scan),
            spy.method(:find),
            spy.method(:pair),
            spy.method(:toPairing)
        );
        return d.on(new $.Arc.ScanResults(fakeIterator())) == d;
    }

    (:test)
    function testOnScanResultsPairNullKeepsSelf(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        spy.found = true;
        var d = new $.Arc.Discovering(
            3,
            spy.method(:scan),
            spy.method(:find),
            spy.method(:pair),
            spy.method(:toPairing)
        );
        return d.on(new $.Arc.ScanResults(fakeIterator())) == d;
    }

    (:test)
    function testOnScanResultsHitTransitions(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        spy.found = true;
        spy.pairFound = true;
        var d = new $.Arc.Discovering(
            3,
            spy.method(:scan),
            spy.method(:find),
            spy.method(:pair),
            spy.method(:toPairing)
        );
        return (
            d.on(new $.Arc.ScanResults(fakeIterator())) == spy.nextPhase
            && spy.scanCalls == 1
            && !spy.lastScan
        );
    }

    (:test)
    function testOnUnknownEventThrows(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Discovering(
            3,
            spy.method(:scan),
            spy.method(:find),
            spy.method(:pair),
            spy.method(:toPairing)
        );
        try {
            d.on(
                new $.Arc.CharacteristicWrite(
                    fakeCharacteristic(),
                    BluetoothLowEnergy.STATUS_SUCCESS
                )
            );
            return false;
        } catch (e) {
            return true;
        }
    }

    class Spy {
        var scanCalls as Number;
        var lastScan as Boolean;
        var found as Boolean;
        var pairFound as Boolean;
        var nextPhase as $.Arc.Phase;

        function initialize() {
            scanCalls = 0;
            lastScan = false;
            found = false;
            pairFound = false;
            nextPhase = new $.Arc.Phase();
        }

        function scan(on as Boolean) as Void {
            scanCalls += 1;
            lastScan = on;
        }

        function find(it as Iterator) as ScanResult? {
            return found ? "hit" as ScanResult : null;
        }

        function pair(r as ScanResult) as Device? {
            return pairFound ? r as Device : null;
        }

        function toPairing(r as ScanResult) as $.Arc.Phase {
            return nextPhase;
        }
    }
}
