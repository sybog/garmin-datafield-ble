import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Test;

module FacadeTest {
    (:test)
    function testComputeDelegatesToInner(logger as Test.Logger) as Boolean {
        var f = new $.Arc.Facade();
        f.set(new Spy());
        return f.compute(Activity.getActivityInfo()).equals("SPY");
    }

    (:test)
    function testInitialStateIsHalt(logger as Test.Logger) as Boolean {
        return new $.Arc.Facade().compute(Activity.getActivityInfo()).equals("HALT");
    }

    (:test)
    function testHaltSwitchesToHalt(logger as Test.Logger) as Boolean {
        var f = new $.Arc.Facade();
        f.set(new Spy());
        f.halt();
        return f.compute(Activity.getActivityInfo()).equals("HALT");
    }

    (:test)
    function testScanResultsAlwaysForwards(logger as Test.Logger) as Boolean {
        var f = new $.Arc.Facade();
        var spy = new Spy();
        f.set(spy);
        f.onScanResults(fakeIterator());
        return spy.scanResultsCalls == 1;
    }

    (:test)
    function testWriteSuccessForwards(logger as Test.Logger) as Boolean {
        var f = new $.Arc.Facade();
        var spy = new Spy();
        f.set(spy);
        f.onCharacteristicWrite(fakeCharacteristic(), BluetoothLowEnergy.STATUS_SUCCESS);
        return spy.writeCalls == 1 && f.compute(Activity.getActivityInfo()).equals("SPY");
    }

    (:test)
    function testWriteFailureHalts(logger as Test.Logger) as Boolean {
        var f = new $.Arc.Facade();
        var spy = new Spy();
        f.set(spy);
        f.onCharacteristicWrite(fakeCharacteristic(), BluetoothLowEnergy.STATUS_WRITE_FAIL);
        return spy.writeCalls == 0 && f.compute(Activity.getActivityInfo()).equals("HALT");
    }

    (:test)
    function testConnectedForwards(logger as Test.Logger) as Boolean {
        var f = new $.Arc.Facade();
        var spy = new Spy();
        f.set(spy);
        f.onConnectedStateChanged(fakeDevice(), BluetoothLowEnergy.CONNECTION_STATE_CONNECTED);
        return spy.connectCalls == 1 && f.compute(Activity.getActivityInfo()).equals("SPY");
    }

    (:test)
    function testDisconnectedHalts(logger as Test.Logger) as Boolean {
        var f = new $.Arc.Facade();
        var spy = new Spy();
        f.set(spy);
        f.onConnectedStateChanged(fakeDevice(), BluetoothLowEnergy.CONNECTION_STATE_DISCONNECTED);
        return spy.connectCalls == 0 && f.compute(Activity.getActivityInfo()).equals("HALT");
    }

    (:test)
    function testProfileSuccessForwards(logger as Test.Logger) as Boolean {
        var f = new $.Arc.Facade();
        var spy = new Spy();
        f.set(spy);
        f.onProfileRegister(fakeUuid(), BluetoothLowEnergy.STATUS_SUCCESS);
        return spy.profileCalls == 1 && f.compute(Activity.getActivityInfo()).equals("SPY");
    }

    (:test)
    function testProfileFailureHalts(logger as Test.Logger) as Boolean {
        var f = new $.Arc.Facade();
        var spy = new Spy();
        f.set(spy);
        f.onProfileRegister(fakeUuid(), BluetoothLowEnergy.STATUS_NOT_ENOUGH_RESOURCES);
        return spy.profileCalls == 0 && f.compute(Activity.getActivityInfo()).equals("HALT");
    }

    (:test)
    function testScanStateSuccessForwards(logger as Test.Logger) as Boolean {
        var f = new $.Arc.Facade();
        var spy = new Spy();
        f.set(spy);
        f.onScanStateChange(
            BluetoothLowEnergy.SCAN_STATE_SCANNING,
            BluetoothLowEnergy.STATUS_SUCCESS
        );
        return spy.scanStateCalls == 1 && f.compute(Activity.getActivityInfo()).equals("SPY");
    }

    (:test)
    function testScanStateFailureHalts(logger as Test.Logger) as Boolean {
        var f = new $.Arc.Facade();
        var spy = new Spy();
        f.set(spy);
        f.onScanStateChange(
            BluetoothLowEnergy.SCAN_STATE_SCANNING,
            BluetoothLowEnergy.STATUS_NOT_ENOUGH_RESOURCES
        );
        return spy.scanStateCalls == 0 && f.compute(Activity.getActivityInfo()).equals("HALT");
    }

    class Spy extends $.Arc.Delegate {
        var writeCalls as Number;
        var connectCalls as Number;
        var profileCalls as Number;
        var scanResultsCalls as Number;
        var scanStateCalls as Number;

        function initialize() {
            $.Arc.Delegate.initialize();
            writeCalls = 0;
            connectCalls = 0;
            profileCalls = 0;
            scanResultsCalls = 0;
            scanStateCalls = 0;
        }

        function compute(info as Info) as String {
            return "SPY";
        }

        function onCharacteristicWrite(ch as Characteristic, s as Status) as Void {
            writeCalls += 1;
        }

        function onConnectedStateChanged(d as Device, s as ConnectionState) as Void {
            connectCalls += 1;
        }

        function onProfileRegister(u as Uuid, s as Status) as Void {
            profileCalls += 1;
        }

        function onScanResults(results as Iterator) as Void {
            scanResultsCalls += 1;
        }

        function onScanStateChange(state as ScanState, s as Status) as Void {
            scanStateCalls += 1;
        }
    }
}
