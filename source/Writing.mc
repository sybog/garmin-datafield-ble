import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.Activity;

module Able {
    typedef OnWrite as (Method() as Void);

    class Writing {
        (:initialized)
        private var _ch as Characteristic;

        private var _canWrite as Boolean = true;

        function initialize(ch as Characteristic) {
            _ch = ch;
        }

        function compute(info as Info) as String {
            Log.debug("write " + _canWrite);
            if (_canWrite) {
                _ch.requestWrite(doWrite(info), {
                    :writeType => BluetoothLowEnergy.WRITE_TYPE_WITH_RESPONSE,
                });
                _canWrite = false;
            }
            return "Writing";
        }

        protected function doWrite(info as Info) as ByteArray {
            return [0x41, 0x42, 0x4c, 0x45]b;
        }

        function onWrite() as Void {
            Log.debug("wrote");
            _canWrite = true;
        }
    }
}
