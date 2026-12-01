import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.System;

//! BLE central for the watch side.
//!
//! Owns the whole link lifecycle: scan, match by advertised service UUID, pair,
//! then discover the NUS RX characteristic. Everything above it talks to the link
//! through startScan()/checkRescan()/retryDiscover()/writePacket().
class BleCentralDelegate extends BluetoothLowEnergy.BleDelegate {

    private var _device as BluetoothLowEnergy.Device? = null;
    private var _chr as BluetoothLowEnergy.Characteristic? = null;
    private var _connected as Boolean = false;
    // Parsed once in initialize(), which always runs before any other method:
    // stringToUuid() allocates, and matchesService() used to run it for every
    // advertisement the radio reported.
    (:initialized)
    private var _svcUuid as BluetoothLowEnergy.Uuid;
    (:initialized)
    private var _rxUuid as BluetoothLowEnergy.Uuid;
    (:debug)
    private var _diagCount as Number = 0;
    private var _scanStartTime as Number = 0;   // Timestamp (ms) of the last scan start.

    function initialize() {
        BluetoothLowEnergy.BleDelegate.initialize();
        _svcUuid = BluetoothLowEnergy.stringToUuid(BleProtocol.NUS_SVC_UUID);
        _rxUuid = BluetoothLowEnergy.stringToUuid(BleProtocol.NUS_RX_UUID);
        // Registering the profile tells the BLE stack to watch our service and
        // characteristic and discover them automatically on connect.
        var profile = {
            :uuid => _svcUuid,
            :characteristics => [{
                :uuid => _rxUuid,
                :descriptors => [] as Array<BluetoothLowEnergy.Uuid>
            }]
        };
        BluetoothLowEnergy.registerProfile(profile);
    }

    function startScan() as Void {
        BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_SCANNING);
        _scanStartTime = System.getTimer();
    }

    //! True once the link to the phone is up.
    //! @return Whether the characteristic is ready to accept writes
    function isConnected() as Boolean {
        return _connected;
    }

    //! Unpair and forget the link. Called from AppBase.onStop().
    function close() as Void {
        if (_device != null) {
            BluetoothLowEnergy.unpairDevice(_device);
            _device = null;
        }
        _connected = false;
        _chr = null;
    }

    //! Restart the scan if it has gone quiet.
    //! Called once per second by compute(); a no-op while connected.
    function checkRescan() as Void {
        if (_connected) { return; }
        var now = System.getTimer();
        if (now - _scanStartTime > BleProtocol.BLE_SCAN_RETRY_MS) {
            debugLog("ble: rescan");
            startScan();
        }
    }

    function onScanResults(scanResults as BluetoothLowEnergy.Iterator) as Void {
        while (true) {
            var item = scanResults.next();
            if (!(item instanceof BluetoothLowEnergy.ScanResult)) { break; }
            // The iterator yields Lang.Object and the checker will not narrow it,
            // so cast once the runtime check has passed.
            var sr = item as BluetoothLowEnergy.ScanResult;

            logScanResult(sr);

            // Filter on the advertised service UUID; the device name takes no
            // part in addressing.
            if (matchesService(sr)) {
                BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
                debugLog("ble: match by service uuid, pairing");
                _device = BluetoothLowEnergy.pairDevice(sr);   // Pairing starts the connection.
                return;
            }
        }
    }

    //! True when the advertisement carries our service UUID.
    //! @param sr A single scan result
    //! @return Whether this advertisement comes from the phone app
    private function matchesService(sr as BluetoothLowEnergy.ScanResult) as Boolean {
        // getServiceUuids() yields an empty iterator, never null, when no
        // service UUIDs were advertised.
        var uuidIter = sr.getServiceUuids();
        while (true) {
            var u = uuidIter.next();
            if (u == null) { break; }
            if (u.equals(_svcUuid)) { return true; }
        }
        return false;
    }

    function onConnectedStateChanged(
        device as BluetoothLowEnergy.Device,
        state as BluetoothLowEnergy.ConnectionState
    ) as Void {
        if (state == BluetoothLowEnergy.CONNECTION_STATE_CONNECTED) {
            _connected = true;
            debugLog("ble: connected");
            discover(device);
        } else {
            _connected = false;
            _chr = null;
            debugLog("ble: disconnected");
        }
    }

    private function discover(device as BluetoothLowEnergy.Device) as Void {
        try {
            var svc = device.getService(_svcUuid);
            if (svc != null) {
                _chr = svc.getCharacteristic(_rxUuid);
                debugLog("ble: char found=" + (_chr != null));
            } else {
                debugLog("ble: service not found");
            }
        } catch (ex instanceof BluetoothLowEnergy.InvalidRequestException) {
            // Leave _chr null so retryDiscover() tries again on the next compute().
            _chr = null;
            debugLog("ble: discover failed: " + ex);
        }
    }

    //! Retry service discovery.
    //! compute() calls this every second, because service discovery finishes after
    //! onConnectedStateChanged() on some firmware.
    function retryDiscover() as Void {
        if (!_connected || _chr != null || _device == null) { return; }
        discover(_device);
    }

    //! Write the payload to the phone's characteristic (20 bytes max).
    //! Does nothing while the link is down.
    //! @param bytes A frame built by RunnerField.encode()
    function writePacket(bytes as ByteArray) as Void {
        if (_connected && _chr != null) {
            try {
                _chr.requestWrite(bytes, { :writeType => BluetoothLowEnergy.WRITE_TYPE_DEFAULT });
            } catch (ex instanceof BluetoothLowEnergy.InvalidRequestException) {
                // The characteristic handle went stale; dropping it makes
                // retryDiscover() fetch a fresh one on the next compute().
                _chr = null;
                debugLog("ble: write failed: " + ex);
            }
        }
    }

    //! Print a diagnostic line. The compiler strips this pair from release
    //! builds, so nothing here ships to the watch.
    (:debug)
    private function debugLog(message as String) as Void {
        System.println(message);
    }

    (:release)
    private function debugLog(message as String) as Void {
    }

    //! Dump the first few scan results. The counter lives inside the debug
    //! variant, because call arguments are still evaluated in release builds.
    (:debug)
    private function logScanResult(sr as BluetoothLowEnergy.ScanResult) as Void {
        if (_diagCount >= BleProtocol.DIAG_MAX_SCAN_RESULTS) { return; }
        _diagCount += 1;
        System.println(
            "ble: scan#" + _diagCount + " name=" + sr.getDeviceName() + " rssi=" + sr.getRssi()
        );
    }

    (:release)
    private function logScanResult(sr as BluetoothLowEnergy.ScanResult) as Void {
    }
}
