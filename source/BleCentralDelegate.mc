import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.System;

//! BLE central for the watch side.
//!
//! Owns the whole link lifecycle: one scan window, pairing by advertised
//! service UUID, service discovery, paced writes, and reconnect after a drop.
//! Everything above it sees exactly one function: tick(info), which drives the
//! link once per compute() and returns the current LinkStatus.State.

class BleCentralDelegate extends BluetoothLowEnergy.BleDelegate {

    private var _device as BluetoothLowEnergy.Device? = null;
    private var _chr as BluetoothLowEnergy.Characteristic? = null;
    private var _state as Number = LinkStatus.STATE_SCANNING;
    private var _deviceName as String = "";
    // Timestamp (ms) when the current scan window closes; 0 = never opened yet.
    private var _scanDeadlineMs as Number = 0;
    private var _writePending as Boolean = false;

    // Parsed once in initialize(), which always runs before any other method:
    // stringToUuid() allocates, and matchesService() used to run it for every
    // advertisement the radio reported.
    (:initialized)
    private var _svcUuid as BluetoothLowEnergy.Uuid;
    (:initialized)
    private var _rxUuid as BluetoothLowEnergy.Uuid;

    // One cached State per kind: tick() never allocates, the connected one is
    // rebuilt only when a link actually comes up.
    private var _statusScanning as LinkStatus.State;
    private var _statusConnected as LinkStatus.State;
    private var _statusTimeout as LinkStatus.State;

    (:debug)
    private var _diagCount as Number = 0;

    function initialize() {
        BluetoothLowEnergy.BleDelegate.initialize();
        _svcUuid = BluetoothLowEnergy.stringToUuid(BleProtocol.NUS_SVC_UUID);
        _rxUuid = BluetoothLowEnergy.stringToUuid(BleProtocol.NUS_RX_UUID);
        _statusScanning = new LinkStatus.State(LinkStatus.STATE_SCANNING, "");
        _statusTimeout = new LinkStatus.State(LinkStatus.STATE_TIMEOUT, "");
        _statusConnected = new LinkStatus.State(LinkStatus.STATE_CONNECTED, "");
        // Registering the profile tells the BLE stack to watch our service and
        // characteristic and discover them automatically on connect.
        var profile = {
            :uuid => _svcUuid,
            :characteristics => [{
                :uuid => _rxUuid,
                :descriptors => [] as Array<BluetoothLowEnergy.Uuid>
            }]
        };
        // CIQ caps registrations at 3 and offers no unregisterProfile(), so a
        // stale registration from a prior run can make this throw. Letting it
        // propagate kills the whole app (and, on the simulator, the VM); degrade
        // to a link that never connects instead — tick() then reports scanning,
        // then timeout, and the watch keeps running.
        try {
            BluetoothLowEnergy.registerProfile(profile);
        } catch (ex instanceof BluetoothLowEnergy.ProfileRegistrationException) {
            debugLog("ble: profile registration failed: " + ex);
        }
    }

    //! Drive the link and report where it stands. Call once per second, from
    //! compute() — the only clock a data field gets (Toybox.Timer is not
    //! available to this app type).
    //!
    //! A connected tick packs the raw Activity.Info metrics into one RUN2 frame
    //! and writes it, unless a write is still in flight. A dropped link is
    //! absorbed here: the UI never sees a "disconnected" state, it just falls
    //! back to SCANNING while one fresh window is open.
    //!
    //! @param info The current activity metrics, straight from compute()
    //! @return The cached state object for the current link state
    function tick(info as Activity.Info) as LinkStatus.State {
        if (_scanDeadlineMs == 0) {
            startScan(); // first tick opens the cold-start window
        }
        if (_state == LinkStatus.STATE_TIMEOUT) {
            return _statusTimeout;
        }
        if (_state == LinkStatus.STATE_SCANNING) {
            // getTimer() wraps; the subtraction stays correct across the wrap.
            if (System.getTimer() - _scanDeadlineMs > 0) {
                return openTimeout();
            }
            return _statusScanning;
        }

        retryDiscover();
        if (_chr != null && !_writePending) {
            writePacket(
                BleProtocol.encodeFrame(
                    info.currentHeartRate,
                    info.currentSpeed,
                    info.currentCadence,
                    info.elapsedDistance,
                    info.timerTime
                )
            );
        }
        return _statusConnected;
    }

    //! Unpair and forget the link. Called from AppBase.onStop().
    function close() as Void {
        if (_device != null) {
            BluetoothLowEnergy.unpairDevice(_device);
            _device = null;
        }
        _state = LinkStatus.STATE_TIMEOUT;
        _chr = null;
        _writePending = false;
    }

    //! Open one scan window: radio on, deadline set, state SCANNING. Used for
    //! the cold start and for the single reconnect after a drop — same window,
    //! same timeout rule (battery first).
    private function startScan() as Void {
        BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_SCANNING);
        _scanDeadlineMs = System.getTimer() + BleProtocol.BLE_SCAN_WINDOW_MS;
        _state = LinkStatus.STATE_SCANNING;
    }

    //! Close the door on scanning for good: radio off, terminal state.
    private function openTimeout() as LinkStatus.State {
        debugLog("ble: scan window closed, stopping");
        BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
        _state = LinkStatus.STATE_TIMEOUT;
        return _statusTimeout;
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
                // The advertised name is the one UI-facing piece of data this
                // layer hands up; empty here falls back at display time.
                _deviceName = orEmpty(sr.getDeviceName());
                _device = BluetoothLowEnergy.pairDevice(sr); // Pairing starts the connection.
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
            _device = device;
            if (_deviceName.length() == 0) {
                // Some stacks report no advertised name; the GATT name is the
                // second and last chance.
                _deviceName = orEmpty(device.getName());
            }
            _statusConnected = new LinkStatus.State(LinkStatus.STATE_CONNECTED, _deviceName);
            _state = LinkStatus.STATE_CONNECTED;
            debugLog("ble: connected");
            discover(device);
        } else if (_state == LinkStatus.STATE_CONNECTED) {
            // Link dropped mid-activity. Reconnect silently: reopen one scan
            // window under the cold-start rule; timing out again is terminal.
            debugLog("ble: disconnected, rescanning");
            _device = null;
            _chr = null;
            _writePending = false;
            startScan();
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
            // Leave _chr null so retryDiscover() tries again on the next tick.
            _chr = null;
            debugLog("ble: discover failed: " + ex);
        }
    }

    //! Retry service discovery. tick() calls this every second, because service
    //! discovery finishes after onConnectedStateChanged() on some firmware.
    private function retryDiscover() as Void {
        if (_state != LinkStatus.STATE_CONNECTED || _chr != null || _device == null) { return; }
        discover(_device);
    }

    //! Write one RUN2 frame to the phone's RX characteristic.
    //!
    //! Exactly one write may be in flight: calling requestWrite() again before
    //! onCharacteristicWrite() fires throws InvalidRequestException (measured
    //! in the field, docs/research/ble-mtu-limits.md §B2). While a write is
    //! pending, tick() drops the frame instead of queueing — a stale telemetry
    //! second is worthless, the next tick carries fresher data.
    private function writePacket(bytes as ByteArray) as Void {
        if (_chr == null) { return; }
        try {
            _chr.requestWrite(bytes, { :writeType => BluetoothLowEnergy.WRITE_TYPE_DEFAULT });
            _writePending = true;
        } catch (ex instanceof BluetoothLowEnergy.InvalidRequestException) {
            // The characteristic handle went stale; dropping it makes
            // retryDiscover() fetch a fresh one on the next tick.
            _chr = null;
            debugLog("ble: write failed: " + ex);
        }
    }

    //! Completion of a requestWrite(): the link is ready for the next frame.
    function onCharacteristicWrite(
        characteristic as BluetoothLowEnergy.Characteristic,
        status as BluetoothLowEnergy.Status
    ) as Void {
        _writePending = false;
    }

    //! A possibly-null name landed as an empty string.
    //! @param value The advertised or GATT name, null when nothing was reported
    //! @return The name, "" when null
    private function orEmpty(value as Lang.String or Null) as String {
        if (value == null) { return ""; }
        return value;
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
