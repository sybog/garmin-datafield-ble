import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Test;

module WritingTest {
    (:test)
    function testWritingComputeWritesOnce(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Writing("SENSOR", spy.method(:write), spy.method(:transform));
        var r = d.compute(Activity.getActivityInfo());
        return (r as String).equals("SENSOR") && spy.writeCalls == 1;
    }

    (:test)
    function testWritingComputeSkipsWhenNotWritable(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Writing("SENSOR", spy.method(:write), spy.method(:transform));
        d.compute(Activity.getActivityInfo());
        d.compute(Activity.getActivityInfo());
        return spy.writeCalls == 1;
    }

    (:test)
    function testWritingOnWriteSuccessKeepsSelf(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Writing("SENSOR", spy.method(:write), spy.method(:transform));
        return (
            d.on(
                new $.Arc.CharacteristicWrite(
                    fakeCharacteristic(),
                    BluetoothLowEnergy.STATUS_SUCCESS
                )
            ) == d
        );
    }

    (:test)
    function testWritingOnWriteSuccessAllowsRewrite(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Writing("SENSOR", spy.method(:write), spy.method(:transform));
        d.compute(Activity.getActivityInfo());
        d.on(
            new $.Arc.CharacteristicWrite(
                fakeCharacteristic(),
                BluetoothLowEnergy.STATUS_SUCCESS
            )
        );
        d.compute(Activity.getActivityInfo());
        return spy.writeCalls == 2;
    }

    (:test)
    function testWritingOnUnknownEventThrows(logger as Test.Logger) as Boolean {
        var spy = new Spy();
        var d = new $.Arc.Writing("SENSOR", spy.method(:write), spy.method(:transform));
        try {
            d.on(new $.Arc.ScanResults(fakeIterator()));
            return false;
        } catch (e) {
            return true;
        }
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
