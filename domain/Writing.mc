import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Activity;

module Arc {
    typedef Write as (Method(v as ByteArray, opts as Opts) as Void);
    typedef Opts as { :writeType as BluetoothLowEnergy.WriteType };
    typedef Transform as (Method(info as Info) as ByteArray);

    class Writing extends Phase {
        (:initialized)
        private var _name as String;
        (:initialized)
        private var _write as Write;
        (:initialized)
        private var _t as Transform;

        private var _canWrite as Boolean = true;

        function initialize(name as String, w as Write, t as Transform) {
            Phase.initialize();
            _name = name;
            _write = w;
            _t = t;
        }

        function compute(info as Info) as String {
            Log.debug("write " + _canWrite);
            if (_canWrite) {
                _write.invoke(_t.invoke(info), {
                    :writeType => BluetoothLowEnergy.WRITE_TYPE_WITH_RESPONSE,
                });
                _canWrite = false;
            }
            return _name;
        }

        function on(e as Event) as Phase {
            if (e instanceof CharacteristicWrite && e.status == BluetoothLowEnergy.STATUS_SUCCESS) {
                Log.debug("wrote");
                _canWrite = true;
                return self;
            }

            throw new Lang.InvalidValueException("unhandled");
        }
    }
}
