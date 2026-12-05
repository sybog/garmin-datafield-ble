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
            System.println("ABLE: write " + _canWrite);
            if (_canWrite) {
                _ch.requestWrite([0x41, 0x42, 0x4c, 0x45]b, {
                    :writeType => BluetoothLowEnergy.WRITE_TYPE_DEFAULT,
                });
                _canWrite = false;
            }
            return "Writing";
        }

        function onWrite() as Void {
            System.println("ABLE: wrote ");
            _canWrite = true;
        }
    }
}
