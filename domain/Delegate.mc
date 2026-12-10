import Toybox.Lang;
import Toybox.BluetoothLowEnergy;
import Toybox.Activity;

module Arc {
    class Delegate extends BluetoothLowEnergy.BleDelegate {
        function initialize() {
            BleDelegate.initialize();
        }

        function compute(info as Info) as String {
            throw new OperationNotAllowedException("not implement");
        }
    }
}
