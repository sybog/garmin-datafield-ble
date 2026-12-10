import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Test;

module ScanningTest {
    (:test)
    function testCountsDown(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Scanning(
            2,
            spy.method(:find),
            spy.method(:toPairing),
            spy.method(:onTimeout)
        );
        var a = d.compute(Activity.getActivityInfo()) as String;
        var b = d.compute(Activity.getActivityInfo()) as String;
        return a.equals("2") && b.equals("1");
    }

    (:test)
    function testTimeoutInvokesOnTimeout(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Scanning(
            0,
            spy.method(:find),
            spy.method(:toPairing),
            spy.method(:onTimeout)
        );
        var r = d.compute(Activity.getActivityInfo()) as String;
        return r.equals("0") && spy.timeoutCalls == 1;
    }

    (:test)
    function testScanResultsMissDoesNotTransition(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Scanning(
            3,
            spy.method(:find),
            spy.method(:toPairing),
            spy.method(:onTimeout)
        );
        d.onScanResults(fakeIterator());
        return spy.toPairingCalls == 0;
    }

    (:test)
    function testScanResultsHitTransitions(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        spy.found = true;
        var d = new $.Arc.Scanning(
            3,
            spy.method(:find),
            spy.method(:toPairing),
            spy.method(:onTimeout)
        );
        d.onScanResults(fakeIterator());
        return spy.toPairingCalls == 1 && spy.lastPaired != null;
    }

    class Spy {
        var found as Boolean;
        var toPairingCalls as Number;
        var lastPaired as ScanResult?;
        var timeoutCalls as Number;

        function initialize() {
            found = false;
            toPairingCalls = 0;
            lastPaired = null;
            timeoutCalls = 0;
        }

        function find(it as Iterator) as ScanResult? {
            return found ? "hit" as ScanResult : null;
        }

        function toPairing(r as ScanResult) as Void {
            toPairingCalls += 1;
            lastPaired = r;
        }

        function onTimeout() as Void {
            timeoutCalls += 1;
        }
    }
}
