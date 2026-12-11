import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Activity;

module Arc {
    typedef Write as (Method(v as ByteArray, opts as Opts) as Void);
    typedef Opts as { :writeType as BluetoothLowEnergy.WriteType };
    typedef Transform as (Method(info as Info) as ByteArray);

    class Writing extends Delegate {
        (:initialized)
        private var _name as String;
        (:initialized)
        private var _write as Write;
        (:initialized)
        private var _t as Transform;

        private var _canWrite as Boolean = true;

        function initialize(name as String, w as Write, t as Transform) {
            Delegate.initialize();
            _name = name;
            _write = w;
            _t = t;
        }

        function toString() as String {
            return "Writing<" + hashCode() + ">";
        }

        function compute(info as Info) as String {
            if (_canWrite) {
                _write.invoke(_t.invoke(info), {
                    :writeType => BluetoothLowEnergy.WRITE_TYPE_WITH_RESPONSE,
                });
                _canWrite = false;
            }
            return _name;
        }

        // Facade forwards only on success and halts on failure
        function onCharacteristicWrite(ch as Characteristic, s as Status) as Void {
            Log.debug("wrote");
            _canWrite = true;
        }
    }
}
