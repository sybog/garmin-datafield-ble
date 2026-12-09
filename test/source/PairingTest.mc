import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Test;

(:test)
function testPairingStartInvokesPairOnce(logger as Test.Logger) as Boolean {
    var spy = new PairingSpy();
    var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:pair), spy.method(:getName), spy.method(:getWrite), spy.method(:toWrite));
    var r = d.compute(Activity.getActivityInfo()) as String;
    return r.equals("Pairing") && spy.pairCalls == 1;
}

(:test)
function testPairingStaysPairing(logger as Test.Logger) as Boolean {
    var spy = new PairingSpy();
    var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:pair), spy.method(:getName), spy.method(:getWrite), spy.method(:toWrite));
    d.compute(Activity.getActivityInfo());
    var r = d.compute(Activity.getActivityInfo()) as String;
    return r.equals("Pairing") && spy.pairCalls == 1;
}

(:test)
function testPairingOnScanResultsKeepsSelf(logger as Test.Logger) as Boolean {
    var spy = new PairingSpy();
    var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:pair), spy.method(:getName), spy.method(:getWrite), spy.method(:toWrite));
    return d.on(new $.Arc.ScanResults(fakeIterator())) == d;
}

(:test)
function testPairingOnProfileRegisterKeepsSelf(logger as Test.Logger) as Boolean {
    var spy = new PairingSpy();
    var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:pair), spy.method(:getName), spy.method(:getWrite), spy.method(:toWrite));
    return d.on(new $.Arc.ProfileRegister(fakeUuid(), BluetoothLowEnergy.STATUS_SUCCESS)) == d;
}

(:test)
function testPairingOnConnectedTransitionsToWrite(logger as Test.Logger) as Boolean {
    var spy = new PairingSpy();
    var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:pair), spy.method(:getName), spy.method(:getWrite), spy.method(:toWrite));
    var next = d.on(new $.Arc.ConnectedStateChanged(fakeDevice(), BluetoothLowEnergy.CONNECTION_STATE_CONNECTED));
    return next == spy.nextPhase && spy.lastWriteName.equals("SensorX") && spy.getNameCalls == 1 && spy.getWriteCalls == 1;
}

(:test)
function testPairingOnDisconnectedThrows(logger as Test.Logger) as Boolean {
    var spy = new PairingSpy();
    var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:pair), spy.method(:getName), spy.method(:getWrite), spy.method(:toWrite));
    try {
        d.on(new $.Arc.ConnectedStateChanged(fakeDevice(), BluetoothLowEnergy.CONNECTION_STATE_DISCONNECTED));
        return false;
    } catch (e) {
        return true;
    }
}

(:test)
function testPairingOnCharacteristicWriteThrows(logger as Test.Logger) as Boolean {
    var spy = new PairingSpy();
    var d = new $.Arc.Pairing(fakeScanResult(), spy.method(:pair), spy.method(:getName), spy.method(:getWrite), spy.method(:toWrite));
    try {
        d.on(new $.Arc.CharacteristicWrite(fakeCharacteristic(), BluetoothLowEnergy.STATUS_SUCCESS));
        return false;
    } catch (e) {
        return true;
    }
}

class PairingSpy {
    var pairCalls as Number;
    var getNameCalls as Number;
    var getWriteCalls as Number;
    var lastWriteName as String;
    var nextPhase as $.Arc.Phase;

    function initialize() {
        pairCalls = 0;
        getNameCalls = 0;
        getWriteCalls = 0;
        lastWriteName = "";
        nextPhase = new $.Arc.Phase();
    }

    function pair(r as ScanResult) as Device? {
        pairCalls += 1;
        return null;
    }

    function getName(it as ScanResult or Device) as String {
        getNameCalls += 1;
        return "SensorX";
    }

    function getWrite(d as Device) as $.Arc.Write {
        getWriteCalls += 1;
        return self.method(:noop);
    }

    function toWrite(name as String, w as $.Arc.Write) as $.Arc.Phase {
        lastWriteName = name;
        return nextPhase;
    }

    function noop(b as ByteArray) as Void {}
}
