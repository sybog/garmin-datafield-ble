import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Activity;

module Able {
    typedef Transform as (Method(info as Info) as ByteArray);

    class Writing {
        (:initialized)
        private var _ch as Characteristic;
        (:initialized)
        private var _name as String;
        (:initialized)
        private var _t as Transform;

        private var _canWrite as Boolean = true;

        function initialize(ch as Characteristic, name as String, t as Transform) {
            _ch = ch;
            _name = name;
            _t = t;
        }

        function compute(info as Info) as String {
            Log.debug("write " + _canWrite);
            if (_canWrite) {
                _ch.requestWrite(_t.invoke(info), {
                    :writeType => BluetoothLowEnergy.WRITE_TYPE_WITH_RESPONSE,
                });
                _canWrite = false;
            }
            return _name;
        }

        function onWrite() as Void {
            Log.debug("wrote");
            _canWrite = true;
        }
    }
}
