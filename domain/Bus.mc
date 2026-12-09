import Toybox.Lang;
import Toybox.Activity;
import Toybox.BluetoothLowEnergy;

module Arc {
    class Bus extends BluetoothLowEnergy.BleDelegate {
        private var _phase as Phase;

        private var _halt as Phase = new Halt();

        function initialize(phase as Phase) {
            BleDelegate.initialize();
            _phase = phase;
        }

        function compute(info as Info) as String {
            return _phase.compute(info);
        }

        function onCharacteristicWrite(ch as Characteristic, status as Status) as Void {
            try {
                _phase = _phase.on(new CharacteristicWrite(ch, status));
            } catch (e instanceof Lang.InvalidValueException) {
                Log.warn(e.getErrorMessage() + ", on write : " + ch + "," + status);
                _phase = _halt;
            }
        }

        function onConnectedStateChanged(device as Device, state as ConnectionState) as Void {
            try {
                _phase = _phase.on(new ConnectedStateChanged(device, state));
            } catch (e instanceof Lang.InvalidValueException) {
                Log.warn(e.getErrorMessage() + ", on connect : " + device + "," + state);
                _phase = _halt;
            }
        }

        function onProfileRegister(uuid as Uuid, status as Status) as Void {
            try {
                _phase = _phase.on(new ProfileRegister(uuid, status));
            } catch (e instanceof Lang.InvalidValueException) {
                Log.warn(e.getErrorMessage() + ", on register : " + uuid + "," + status);
                _phase = _halt;
            }
        }

        function onScanResults(scanResults as Iterator) as Void {
            try {
                _phase = _phase.on(new ScanResults(scanResults));
            } catch (e instanceof Lang.InvalidValueException) {
                Log.warn(e.getErrorMessage() + ", on scanned : " + scanResults);
                _phase = _halt;
            }
        }

        function onScanStateChange(scanState as ScanState, status as Status) as Void {
            try {
                _phase = _phase.on(new ScanStateChange(scanState, status));
            } catch (e instanceof Lang.InvalidValueException) {
                Log.warn(e.getErrorMessage() + ", on scan set : " + scanState + "," + status);
                _phase = _halt;
            }
        }
    }
}
