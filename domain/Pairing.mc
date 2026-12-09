import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;

module Arc {
    typedef ToWriting as (Method(r as ScanResult, d as Device) as Phase);

    class Pairing extends Phase {
        (:initialized)
        private var _scanResult as ScanResult;
        (:initialized)
        private var _toWriting as ToWriting;

        function initialize(r as ScanResult, w as ToWriting) {
            Phase.initialize();
            _scanResult = r;
            _toWriting = w;
        }

        function compute(info as Info) as String {
            return "Pairing";
        }

        function on(e as Event) as Phase {
            if (isScanStateSuccess(e) || isProfileRegisterSuccess(e)) {
                return self;
            }

            if (isConnected(e)) {
                return _toWriting.invoke(_scanResult, (e as ConnectedStateChanged).device);
            }

            throw new Lang.InvalidValueException("unhandled");
        }

        function isScanStateSuccess(e as Event) as Boolean {
            return e instanceof ScanStateChange && e.status == BluetoothLowEnergy.STATUS_SUCCESS;
        }

        function isProfileRegisterSuccess(e as Event) as Boolean {
            return e instanceof ProfileRegister && e.status == BluetoothLowEnergy.STATUS_SUCCESS;
        }

        function isConnected(e as Event) as Boolean {
            return (
                e instanceof ConnectedStateChanged &&
                e.state == BluetoothLowEnergy.CONNECTION_STATE_CONNECTED
            );
        }
    }
}
