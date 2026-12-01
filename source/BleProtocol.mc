import Toybox.Activity;
import Toybox.Lang;
import Toybox.Math;

//! Wire constants shared by the BLE transport and the telemetry frame encoder.
module BleProtocol {

    // Service and characteristics follow the de-facto standard Nordic UART
    // Service (NUS): the watch is a central, so it writes the RX characteristic.
    const NUS_SVC_UUID = "6e400001-b5a3-f393-e0a9-e50e24dcca9e";
    const NUS_RX_UUID = "6e400002-b5a3-f393-e0a9-e50e24dcca9e";

    // Frame magic is ASCII "RUN1" (52 55 4E 31), readable straight from a hex dump.
    // The trailing '1' welds the schema version into the magic: change the layout
    // and the whole frame stops matching, so a receiver drops it instead of
    // silently parsing fields at the wrong offsets.
    const RUN_MAGIC = [0x52, 0x55, 0x4E, 0x31] as Array<Number>;

    const BLE_SCAN_RETRY_MS = 15000;

    // Below this speed the fix is noise, not running: pace is reported as 0.
    const PACE_MIN_SPEED_MPS = 0.1;

    const BYTE_MASK = 0xFF;

    // How many scan results the (:debug) scan dump prints.
    const DIAG_MAX_SCAN_RESULTS = 5;

    //! Build the telemetry frame: RUN1 magic plus five metrics, 14 bytes big
    //! endian (byte layout table in README).
    //! The encoder takes plain numbers rather than Activity.Info, which cannot be
    //! constructed outside an activity, so the frame layout stays unit testable.
    //! @param hr Heart rate in beats per minute
    //! @param pace Pace in seconds per kilometer
    //! @param cadence Cadence in steps per minute
    //! @param meters Distance in whole meters
    //! @param seconds Elapsed time in whole seconds
    //! @return The frame ready for BleCentralDelegate.writePacket()
    function encodeFrame(
        hr as Number,
        pace as Number,
        cadence as Number,
        meters as Number,
        seconds as Number
    ) as ByteArray {
        return [
            RUN_MAGIC[0],
            RUN_MAGIC[1],
            RUN_MAGIC[2],
            RUN_MAGIC[3],
            hr & BYTE_MASK,
            (pace >> 8) & BYTE_MASK,
            pace & BYTE_MASK,
            cadence & BYTE_MASK,
            (meters >> 16) & BYTE_MASK,
            (meters >> 8) & BYTE_MASK,
            meters & BYTE_MASK,
            (seconds >> 16) & BYTE_MASK,
            (seconds >> 8) & BYTE_MASK,
            seconds & BYTE_MASK
        ]b;
    }

    //! Whole seconds per kilometer, rounded.
    //! @param speed Current speed in meters per second, null when unavailable
    //! @return Pace in seconds per kilometer, 0 when no usable speed is reported
    function paceSeconds(speed as Float or Null) as Number {
        if (speed != null && speed > PACE_MIN_SPEED_MPS) {
            return Math.round(Units.METERS_PER_KM / speed).toNumber();
        }
        return 0;
    }
}
