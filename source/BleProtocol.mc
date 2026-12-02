import Toybox.Lang;
import Toybox.Math;

module BleProtocol {

    // Service and characteristics follow the de-facto standard Nordic UART
    // Service (NUS): the watch is a central, so it writes the RX characteristic.
    const NUS_SVC_UUID = "6e400001-b5a3-f393-e0a9-e50e24dcca9e";
    const NUS_RX_UUID = "6e400002-b5a3-f393-e0a9-e50e24dcca9e";

    // One scan window: no match before it closes means TIMEOUT, radio off,
    // stop (silence saves battery). A link dropped after connect reopens the
    // very same window once; timing out again is terminal for this activity.
    const BLE_SCAN_WINDOW_MS = 15000;

    // How many scan results the (:debug) scan dump prints.
    const DIAG_MAX_SCAN_RESULTS = 5;

    const BYTE_MASK = 0xFF;

    // Tag is ASCII "R1" (52 31): letter = activity profile, digit = layout
    // version. Bumping the layout means a new digit, never editing R1 in place.
    const RUN1_TAG = [0x52, 0x31] as Array<Number>;
    const RUN1_FRAME_BYTES = 10;

    // 0xFF / 0xFFFF are "no data", so a live value must never reach them.
    const U8_NULL = 0xFF;
    const U16_NULL = 0xFFFF;
    const U16_SATURATE = 65534;

    const SPEED_SCALE = 100.0; // one tick = 0.01 m/s
    const DISTANCE_SCALE = 1.0; // one tick = 1 m
    const MS_PER_SECOND = 1000.0;

    // RUN1 telemetry, 10 bytes big endian (layout table in README):
    // tag "R1" | hr u8 | cadence u8 | speed u16 0.01 m/s | distance u16 m |
    // timer u16 s.
    function encodeRun1Frame(
        hr as Lang.Number or Null,
        speed as Lang.Float or Null,
        cadence as Lang.Number or Null,
        meters as Lang.Float or Null,
        timerMs as Lang.Number or Null
    ) as ByteArray {
        var speedRaw = scaleTo16(speed, SPEED_SCALE);
        var distRaw = scaleTo16(meters, DISTANCE_SCALE);
        var timerRaw = secondsTo16(timerMs);
        return [
            RUN1_TAG[0],
            RUN1_TAG[1],
            raw8(hr),
            raw8(cadence),
            (speedRaw >> 8) & BYTE_MASK,
            speedRaw & BYTE_MASK,
            (distRaw >> 8) & BYTE_MASK,
            distRaw & BYTE_MASK,
            (timerRaw >> 8) & BYTE_MASK,
            timerRaw & BYTE_MASK
        ]b;
    }

    // An Activity.Info integer straight into its u8 slot, null as "no data".
    function raw8(value as Lang.Number or Null) as Number {
        if (value == null) { return U8_NULL; }
        return orZeroNumber(value) & BYTE_MASK;
    }

    // A Float metric scaled to its tick and rounded, saturating one below the
    // sentinel so 65534 m / 655.34 m/s stay readable and 0xFFFF stays "no data".
    function scaleTo16(value as Lang.Float or Null, scale as Float) as Number {
        if (value == null) { return U16_NULL; }
        return clampTo16(Math.round(orZeroFloat(value) * scale).toNumber());
    }

    // timerTime is the one field whose unit differs from its slot: ms to s.
    function secondsTo16(timerMs as Lang.Number or Null) as Number {
        if (timerMs == null) { return U16_NULL; }
        return clampTo16(Math.round(orZeroNumber(timerMs) / MS_PER_SECOND).toNumber());
    }

    function clampTo16(raw as Number) as Number {
        if (raw < 0) { return 0; }
        if (raw > U16_SATURATE) { return U16_SATURATE; }
        return raw;
    }

    // The checker will not narrow a `X or Null` by an early return, so the null
    // tests above still hand the value through here before doing arithmetic.
    function orZeroNumber(value as Lang.Number or Null) as Number {
        if (value == null) { return 0; }
        return value;
    }

    function orZeroFloat(value as Lang.Float or Null) as Float {
        if (value == null) { return 0.0; }
        return value;
    }
}
