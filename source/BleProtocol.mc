import Toybox.Lang;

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
}
