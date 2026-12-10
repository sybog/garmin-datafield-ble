import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Test;

module PairingTest {
    (:test)
    function testComputeReturnsPairing(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:toWriting));
        return (d.compute(Activity.getActivityInfo()) as String).equals("Pairing");
    }

    (:test)
    function testOnConnectedInvokesToWriting(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:toWriting));
        d.onConnectedStateChanged(
            fakeDevice(),
            BluetoothLowEnergy.CONNECTION_STATE_CONNECTED
        );
        return spy.toWritingCalls == 1;
    }

    class Spy {
        var toWritingCalls as Number;

        function initialize() {
            toWritingCalls = 0;
        }

        function toWriting(r as ScanResult, d as Device) as Void {
            toWritingCalls += 1;
        }
    }
}
