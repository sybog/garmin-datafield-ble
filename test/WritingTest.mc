import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Test;

module WritingTest {
    (:test)
    function testComputeWritesOnce(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Writing("SENSOR", spy.method(:write), spy.method(:transform));
        var r = d.compute(Activity.getActivityInfo()) as String;
        return r.equals("SENSOR") && spy.writeCalls == 1;
    }

    (:test)
    function testComputeSkipsWhenNotWritable(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Writing("SENSOR", spy.method(:write), spy.method(:transform));
        d.compute(Activity.getActivityInfo());
        d.compute(Activity.getActivityInfo());
        return spy.writeCalls == 1;
    }

    (:test)
    function testOnWriteSuccessAllowsRewrite(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Writing("SENSOR", spy.method(:write), spy.method(:transform));
        d.compute(Activity.getActivityInfo());
        d.onCharacteristicWrite(fakeCharacteristic(), BluetoothLowEnergy.STATUS_SUCCESS);
        d.compute(Activity.getActivityInfo());
        return spy.writeCalls == 2;
    }

    class Spy {
        var writeCalls as Number;
        var transformCalls as Number;

        function initialize() {
            writeCalls = 0;
            transformCalls = 0;
        }

        function write(v as ByteArray, opts as $.Arc.Opts) as Void {
            writeCalls += 1;
        }

        function transform(info as Info) as ByteArray {
            transformCalls += 1;
            return [0x01]b;
        }
    }
}
