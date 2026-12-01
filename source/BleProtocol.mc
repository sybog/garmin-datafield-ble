import Toybox.Lang;

//! Wire constants and the raw telemetry frame encoder shared by the BLE
//! transport and the phone-side peer.
module BleProtocol {

    // Service and characteristics follow the de-facto standard Nordic UART
    // Service (NUS): the watch is a central, so it writes the RX characteristic.
    const NUS_SVC_UUID = "6e400001-b5a3-f393-e0a9-e50e24dcca9e";
    const NUS_RX_UUID = "6e400002-b5a3-f393-e0a9-e50e24dcca9e";

    // Frame magic is ASCII "RUN2" (52 55 4E 32), readable straight from a hex
    // dump. The trailing '2' welds the schema version into the magic: change
    // the layout and the whole frame stops matching, so a receiver drops it
    // instead of silently parsing fields at the wrong offsets.
    const RUN_MAGIC = [0x52, 0x55, 0x4E, 0x32] as Array<Number>;

    // One scan window: no match before it closes means TIMEOUT, radio off,
    // stop (silence saves battery). A link dropped after connect reopens the
    // very same window once; timing out again is terminal for this activity.
    const BLE_SCAN_WINDOW_MS = 15000;

    const BYTE_MASK = 0xFF;

    // IEEE754 binary32 layout constants, used by float32Bits().
    const EXP_BIAS = 127;
    const MANTISSA_SCALE = 8388608.0; // 2^23
    const MANTISSA_MASK = 0x7FFFFF;
    const MAX_NORMAL_BITS = 0x7F7FFFFF; // saturate overflow here, sign kept

    // How many scan results the (:debug) scan dump prints.
    const DIAG_MAX_SCAN_RESULTS = 5;

    //! Build the RUN2 telemetry frame, 18 bytes big endian (layout table in
    //! README): magic 4 | hr u8 | cadence u8 | speed float32 | distance
    //! float32 | timer u32 ms.
    //!
    //! Raw pass-through: the wire types mirror the source types exactly. The
    //! Activity.Info integers (hr, cadence, timerTime) go as integers; the two
    //! Float fields (currentSpeed m/s, elapsedDistance m) go as their exact
    //! IEEE754 bit patterns. No derived metrics, no unit conversions, no
    //! rounding — the phone interprets. Nulls land as 0.0 / 0 ("no data").
    //!
    //! 18 bytes fits the 20-byte requestWrite() hard cap every CIQ write faces
    //! regardless of negotiated MTU (docs/research/ble-mtu-limits.md §A1);
    //! the surplus 2 bytes are headroom for future fields, not slack.
    //!
    //! @param hr Heart rate in bpm, null when no sensor data
    //! @param speed Current speed in m/s, null when unavailable
    //! @param cadence Cadence in rpm, null when unavailable
    //! @param meters Elapsed distance in meters, null when unavailable
    //! @param timerMs Timer value in milliseconds, null when unavailable
    //! @return The frame ready for Characteristic.requestWrite()
    function encodeFrame(
        hr as Lang.Number or Null,
        speed as Lang.Float or Null,
        cadence as Lang.Number or Null,
        meters as Lang.Float or Null,
        timerMs as Lang.Number or Null
    ) as ByteArray {
        var speedBits = float32Bits(orZeroFloat(speed));
        var distBits = float32Bits(orZeroFloat(meters));
        var timer = orZeroNumber(timerMs);
        return [
            RUN_MAGIC[0],
            RUN_MAGIC[1],
            RUN_MAGIC[2],
            RUN_MAGIC[3],
            orZeroNumber(hr) & BYTE_MASK,
            orZeroNumber(cadence) & BYTE_MASK,
            (speedBits >> 24) & BYTE_MASK,
            (speedBits >> 16) & BYTE_MASK,
            (speedBits >> 8) & BYTE_MASK,
            speedBits & BYTE_MASK,
            (distBits >> 24) & BYTE_MASK,
            (distBits >> 16) & BYTE_MASK,
            (distBits >> 8) & BYTE_MASK,
            distBits & BYTE_MASK,
            (timer >> 24) & BYTE_MASK,
            (timer >> 16) & BYTE_MASK,
            (timer >> 8) & BYTE_MASK,
            timer & BYTE_MASK
        ]b;
    }

    //! The IEEE754 binary32 bit pattern of a Float, as a signed Number.
    //!
    //! Monkey C has no float-to-bits primitive, so the three fields are
    //! extracted with exact operations only: scaling by powers of two never
    //! rounds a normal float, and (v - 1.0) * 2^23 lands on an exact integer
    //! because the significand of a binary32 fits in 24 bits. No log or pow,
    //! so there is no rounding trap. The phone rebuilds the value with one
    //! Float.fromBits() call.
    //!
    //! Domain: sports metrics, non-negative normals (0 handled). A subnormal
    //! flushes to signed zero and an overflow saturates to max normal — neither
    //! is reachable from Activity.Info in a real activity.
    //!
    //! @param value The Float to decompose
    //! @return The 32-bit pattern (as a signed Number)
    function float32Bits(value as Lang.Float) as Number {
        if (value == 0.0) { return 0; }
        var sign = 0;
        var v = value;
        if (v < 0.0) {
            sign = 1;
            v = v.abs();
        }
        // Normalize into [1, 2), tracking the exponent.
        var e = 0;
        while (v >= 2.0) {
            v = v / 2.0;
            e += 1;
        }
        while (v < 1.0) {
            v = v * 2.0;
            e -= 1;
        }
        var biased = e + EXP_BIAS;
        if (biased >= 255) { return (sign << 31) | MAX_NORMAL_BITS; }
        if (biased <= 0) { return sign << 31; }
        var mantissa = ((v - 1.0) * MANTISSA_SCALE).toNumber();
        return (sign << 31) | (biased << 23) | (mantissa & MANTISSA_MASK);
    }

    //! An Activity.Info number with its null collapsed to 0.
    //! @param value A raw metric, null when the sensor has nothing
    //! @return The value, 0 when null
    function orZeroNumber(value as Lang.Number or Null) as Number {
        if (value == null) { return 0; }
        return value;
    }

    //! An Activity.Info float with its null collapsed to 0.0.
    //! @param value A raw metric, null when the sensor has nothing
    //! @return The value, 0.0 when null
    function orZeroFloat(value as Lang.Float or Null) as Float {
        if (value == null) { return 0.0; }
        return value;
    }
}
