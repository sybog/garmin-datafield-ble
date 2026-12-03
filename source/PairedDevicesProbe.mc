import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;

//! Prototype probe: report the first natively paired device (paired via the
//! watch's own system flow) and its connection status. One line, no BLE
//! scanning/pairing of our own.
class PairedDevicesProbe {

    function tick(info as Activity.Info) as Lang.String {
        var it = BluetoothLowEnergy.getPairedDevices();
        var device = it.next() as BluetoothLowEnergy.Device?;
        if (device == null) { return "none"; }
        var name = device.getName();
        if (name == null || name.length() == 0) { name = "?"; }
        var status = device.isConnected() ? "connected" : "disconnected";
        return name + " " + status;
    }
}
