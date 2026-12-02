import Toybox.Activity;
import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! BLE central for the watch side: one scan window, pairing by advertised
//! service UUID, service discovery, paced writes, reconnect after a drop.
//! Everything above it drives the link through tick(info), once per compute().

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

    // Loaded once: loadResource() is expensive and tick() runs every second.
    private var _scanningText as String = "";
    private var _timeoutText as String = "";
    private var _connectedText as String = ""; // shown when no name was reported
    private var _linkText as String = ""; // what a connected tick shows

    (:debug)
    private var _diagCount as Number = 0;

    function initialize() {
        BluetoothLowEnergy.BleDelegate.initialize();
        _svcUuid = BluetoothLowEnergy.stringToUuid(BleProtocol.NUS_SVC_UUID);
        _rxUuid = BluetoothLowEnergy.stringToUuid(BleProtocol.NUS_RX_UUID);
        _scanningText = WatchUi.loadResource($.Rez.Strings.FieldScanning) as String;
        _timeoutText = WatchUi.loadResource($.Rez.Strings.FieldScanTimeout) as String;
        _connectedText = WatchUi.loadResource($.Rez.Strings.FieldConnected) as String;
        _linkText = _connectedText;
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
    //! A connected tick packs the raw Activity.Info metrics into one RUN1 frame
    //! and writes it, unless a write is still in flight. A dropped link is
    //! absorbed here: the UI never sees a "disconnected" state, it just falls
    //! back to SCANNING while one fresh window is open.
    //!
    //! @param info The current activity metrics, straight from compute()
    //! @return The text for the field this second, one of the cached strings
    function tick(info as Activity.Info) as String {
        if (_scanDeadlineMs == 0) {
            startScan(); // first tick opens the cold-start window
        }
        if (_state == LinkStatus.STATE_TIMEOUT) {
            return _timeoutText;
        }
        if (_state == LinkStatus.STATE_SCANNING) {
            // getTimer() wraps only after weeks of uptime; the raw difference is fine.
            if (System.getTimer() - _scanDeadlineMs > 0) {
                openTimeout();
                return _timeoutText;
            }
            return _scanningText;
        }

        retryDiscover();
        if (_chr != null && !_writePending) {
            writePacket(
                BleProtocol.encodeRun1Frame(
                    info.currentHeartRate,
                    info.currentSpeed,
                    info.currentCadence,
                    info.elapsedDistance,
                    info.timerTime
                )
            );
        }
        return _linkText;
    }

    //! Forget the link and return to the cold-start condition. onStop().
    function close() as Void {
        if (_device != null) {
            BluetoothLowEnergy.unpairDevice(_device);
            _device = null;
        }
        // onStop() can land mid-scan, and nothing else shuts the radio off.
        BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
        _chr = null;
        _writePending = false;
        _deviceName = "";
        _linkText = _connectedText;
        _state = LinkStatus.STATE_SCANNING;
        _scanDeadlineMs = 0;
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
    private function openTimeout() as Void {
        debugLog("ble: scan window closed, stopping");
        BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
        _state = LinkStatus.STATE_TIMEOUT;
    }

    function onScanResults(scanResults as BluetoothLowEnergy.Iterator) as Void {
        // A batch can land after we stopped looking. Pairing in response would
        // replace _device while _chr still names the old peer's characteristic.
        if (_state != LinkStatus.STATE_SCANNING || _device != null) { return; }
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
                pair(sr);
                return;
            }
        }
    }

    //! Pairing is what starts the connection.
    private function pair(sr as BluetoothLowEnergy.ScanResult) as Void {
        try {
            _device = BluetoothLowEnergy.pairDevice(sr);
        } catch (ex instanceof BluetoothLowEnergy.DevicePairException) {
            // Store full: no way to free an entry we hold no handle to, so a
            // retry can only reach the same result.
            debugLog("ble: pair threw: " + ex);
            openTimeout();
            return;
        }
        if (_device == null) {
            debugLog("ble: pair returned null");
            openTimeout();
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
            // A link whose peer reported no name shows the plain label.
            _linkText = _deviceName.length() == 0 ? _connectedText : _deviceName;
            _state = LinkStatus.STATE_CONNECTED;
            debugLog("ble: connected");
            discover(device);
        } else if (_state == LinkStatus.STATE_CONNECTED) {
            // Link dropped mid-activity. Reconnect silently: reopen one scan
            // window under the cold-start rule; timing out again is terminal.
            debugLog("ble: disconnected, rescanning");
            // The pairing store is finite; without this a few drops would
            // exhaust it and lock the reconnect path out.
            if (_device != null) {
                BluetoothLowEnergy.unpairDevice(_device);
            }
            _device = null;
            _chr = null;
            _writePending = false;
            // A reconnect that arrives without a scan match must not show the
            // previous peer's name.
            _deviceName = "";
            _linkText = _connectedText;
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

    //! Write one RUN1 frame to the phone's RX characteristic.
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
