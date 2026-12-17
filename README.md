# ARC - BLE Data Field for Garmin

A Connect IQ data field that streams activity data to nearby peripherals over Bluetooth Low Energy.

> **Status:** Under active development and not ready for use yet.

## Features

- [x] Cache the last pairing result to skip rescanning on reconnect
- [x] Register a GATT service using vendor-specific (non-SIG) 128-bit UUIDs

## Gotchas (measured on real hardware/simulator)

### BLE

1. **`registerProfile()` is mandatory.** Without it the CIQ BLE stack does not auto-discover services after connection, `getService()` returns null and writes are silently skipped.
2. **`WRITE_TYPE_DEFAULT` is actually a write-without-response.** When the peripheral characteristic only declares `.write` (write-with-response), the responseless command is dropped at the peripheral's ATT layer with no response, while the watch still reports success. Use `WRITE_TYPE_WITH_RESPONSE` to match what the characteristic actually supports.
3. **Hard cap of 20 bytes per write.**
4. **`onProfileRegister` must not gate scanning.** The callback only arrives once a scan or a device pairing has started; waiting for it to report success before starting the scan means waiting for a callback that only scanning itself triggers — deadlock. Start scanning right after registration; `onProfileRegister` is only for reporting non-success statuses.

### Simulator

5. **The signing key must be the same one VS Code uses (developer_key).** The simulator installs by app id + signature; a build signed with another key is silently discarded and the screen keeps showing the old code. The tell is `Signature check failed` in the VM log `CIQ_LOG.YML`.
