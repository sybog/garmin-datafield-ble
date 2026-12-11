import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;

module Arc {
    typedef ToWriting as (Method(r as ScanResult, d as Device) as Void);

    class Pairing extends Delegate {
        (:initialized)
        private var _scanResult as ScanResult;
        (:initialized)
        private var _toWriting as ToWriting;

        function initialize(r as ScanResult, w as ToWriting) {
            Delegate.initialize();
            _scanResult = r;
            _toWriting = w;
        }

        function toString() as String {
            return "Pairing<" + hashCode() + ">";
        }

        function compute(info as Info) as String {
            return "Pairing";
        }

        // Facade only forwards when connected; go straight to writing with the device
        function onConnectedStateChanged(d as Device, s as ConnectionState) as Void {
            _toWriting.invoke(_scanResult, d);
        }
    }
}
