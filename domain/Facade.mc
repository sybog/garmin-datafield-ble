import Toybox.Lang;
import Toybox.BluetoothLowEnergy;
import Toybox.Activity;

module Arc {
    class Facade extends Delegate {
        (:initialized)
        private var _halt as Delegate = new Halt();
        (:initialized)
        private var _delegate as Delegate = _halt;

        function initialize() {
            Delegate.initialize();            
        }

        function compute(info as Info) as String {
            return _delegate.compute(info);
        }

        (:debug)
        function set(d as Delegate) as Void {
            Log.debug("" + _delegate + " -> " + d);
            _delegate = d;
        }

        (:release)
        function set(d as Delegate) as Void {
            _delegate = d;
        }

        function halt() as Void {
            set(_halt);
        }

        function onCharacteristicWrite(ch as Characteristic, s as Status) as Void {
            if (s == STATUS_SUCCESS) {
                _delegate.onCharacteristicWrite(ch, s);
            } else {
                Log.warn("failed to write " + ch);
                _delegate = _halt;
            }
        }

        function onConnectedStateChanged(d as Device, s as ConnectionState) as Void {
            if (s == CONNECTION_STATE_CONNECTED) {
                _delegate.onConnectedStateChanged(d, s);
            } else {
                Log.warn("disconnected " + d);
                _delegate = _halt;
            }
        }

        function onProfileRegister(u as Uuid, s as Status) as Void {
            if (s == STATUS_SUCCESS) {
                _delegate.onProfileRegister(u, s);
            } else {
                Log.warn("failed to register profile " + u);
                _delegate = _halt;
            }
        }

        function onScanResults(scanResults as Iterator) as Void {
            _delegate.onScanResults(scanResults);
        }

        function onScanStateChange(scanState as ScanState, s as Status) as Void {
            if (s == STATUS_SUCCESS) {
                _delegate.onScanStateChange(scanState, s);
            } else {
                Log.warn("failed to set scan " + scanState);
                _delegate = _halt;
            }
        }

        class Halt extends $.Arc.Delegate {
            function initialize() {
                Delegate.initialize();
            }

            function toString() as String {
                return "Halt<" + hashCode() + ">";
            }

            function compute(info as Info) as String {
                return "HALT";
            }
        }
    }
}
