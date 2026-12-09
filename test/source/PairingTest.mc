import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Test;

module PairingTest {
    (:test)
    function testPairingComputeReturnsPairing(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:toWriting));
        var r = d.compute(Activity.getActivityInfo()) as String;
        return r.equals("Pairing");
    }

    (:test)
    function testPairingOnScanStateChangeKeepsSelf(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:toWriting));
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
    function testPairingOnProfileRegisterKeepsSelf(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:toWriting));
        return d.on(new $.Arc.ProfileRegister(fakeUuid(), BluetoothLowEnergy.STATUS_SUCCESS)) == d;
    }

    (:test)
    function testPairingOnConnectedTransitionsToWriting(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:toWriting));
        var next = d.on(
            new $.Arc.ConnectedStateChanged(
                fakeDevice(),
                BluetoothLowEnergy.CONNECTION_STATE_CONNECTED
            )
        );
        return next == spy.nextPhase && spy.toWritingCalls == 1;
    }

    (:test)
    function testPairingOnDisconnectedThrows(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:toWriting));
        try {
            d.on(
                new $.Arc.ConnectedStateChanged(
                    fakeDevice(),
                    BluetoothLowEnergy.CONNECTION_STATE_DISCONNECTED
                )
            );
            return false;
        } catch (e) {
            return true;
        }
    }

    (:test)
    function testPairingOnScanResultsThrows(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:toWriting));
        try {
            d.on(new $.Arc.ScanResults(fakeIterator()));
            return false;
        } catch (e) {
            return true;
        }
    }

    (:test)
    function testPairingOnCharacteristicWriteThrows(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:toWriting));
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
        var toWritingCalls as Number;
        var nextPhase as $.Arc.Phase;

        function initialize() {
            toWritingCalls = 0;
            nextPhase = new $.Arc.Phase();
        }

        function toWriting(r as ScanResult, d as Device) as $.Arc.Phase {
            toWritingCalls += 1;
            return nextPhase;
        }
    }
}
