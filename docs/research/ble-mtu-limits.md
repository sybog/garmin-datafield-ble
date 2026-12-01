# Is the 20-byte BLE write payload limit effectively HARD for a Connect IQ central?

**Research date:** 2026-12-01
**Target:** BLE data field for fenix 7X (Connect IQ API 4.x, SDK 9.3.0). Must push ~1 telemetry
frame/second to an Android phone running a GATT **server** (peripheral role) that exposes a Nordic
UART Service (NUS) RX characteristic. The watch is the BLE **central** and the GATT/ATT **client**
(it issues `requestWrite`).
**Core question:** Is a 20-byte single-write payload a hard ceiling for a CIQ app writing to a
characteristic, or is there a supported path to a larger single write?

---

## TL;DR verdict

**(a) The 20-byte single-write ceiling is HARD and officially documented — budget ≤20 bytes per
`Characteristic.requestWrite()`. There is NO supported path to a larger single write.**

- **Decisive, official fact:** the Connect IQ API itself throws `InvalidRequestException` for any
  `requestWrite()` whose value is **longer than 20 bytes** — "Support for long writes is not
  implemented." This is enforced at the **API layer, independent of the negotiated ATT_MTU**, so even
  a larger negotiated MTU would not raise it. (Official doc quote in §A1.)
- **No MTU API exists** in CIQ (verified by grep of SDK 9.3.0 — 0 matches for `mtu` in
  `api.debug.xml` and `method_list.html`). The app cannot request, raise, or even read the MTU (§A2).
- **Spec background:** at the BLE default `ATT_MTU = 23`, a single ATT Write carries
  `ATT_MTU − 3 = 20` value bytes. MTU exchange is **client-initiated and once-per-connection**; a
  GATT **server** (our phone) cannot initiate it (§A3–A4).
- **Android peripheral side cannot rescue it:** `BluetoothGattServer` exposes **no public API to set
  or initiate MTU** (verified in current reference docs *and* historical AOSP source). It only learns
  the negotiated MTU reactively via `onMtuChanged`. So the phone-as-peripheral cannot force a larger
  MTU on the watch (§A6).
- **The "517 max MTU" framing in the brief is imprecise:** the Core Spec caps an **attribute value at
  512 octets** (Vol 3 Part F §3.2.9); 517 is an *implementation* constant (AOSP `GATT_MAX_MTU_SIZE`),
  not a spec number (§A5). This is moot for CIQ anyway, because CIQ's API cap (20) binds first.
- **Community consensus** (not staff) matches: MTU exchange on CIQ lands at the default, larger
  writes have been requested for years with no change, and the only sanctioned pattern is to
  **chunk at the application layer** into ≤20-byte writes, **serialized** behind
  `onCharacteristicWrite()` (§B).

**Design consequence:** keep each telemetry frame **≤20 bytes** (ideally add a 1–2 byte
seq/length header *inside* the 20). If a frame must exceed 20 bytes, fragment it in the NUS payload
and reassemble on the phone. At ~1 frame/second, throughput is a non-issue (see §C). **Confirm on a
real fenix 7X — the simulator's BLE bridge is broken (`CIQQA-4692`), so it cannot validate writes at
all.**

---

## A. Officially documented / spec facts

Primary sources: local SDK 9.3.0 (`SDK="/Users/zhongl/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.3.0-2026-10-20-95888f262"`), developer.garmin.com, the Bluetooth SIG Core Specification, AOSP source, and developer.android.com. Community/first-hand reports are separated into §B.

### A1. The Connect IQ API hard-caps a single `requestWrite` at 20 bytes — VERBATIM, official

> "`requestWrite(value as Lang.ByteArray, options as { :writeType as BluetoothLowEnergy.WriteType })`
> as **Void** — Requests a write operation … **Support for long writes is not implemented. Requesting
> a write on a characteristic longer than 20 bytes will cause an `InvalidRequestException`.**"
> — `Toybox.BluetoothLowEnergy.Characteristic` (Instance Method Details) ·
> local `$SDK/doc/Toybox/BluetoothLowEnergy/Characteristic.html` (verified present) ·
> https://developer.garmin.com/connect-iq/api-docs/Toybox/BluetoothLowEnergy/Characteristic.html

The same "long writes not implemented" sentence appears on `.../Descriptor.html`, and the read side is
symmetrical: `requestRead()` — "**Support for long reads is not implemented.**"

**Reading:** this is the controlling fact for our design. The 20-byte ceiling is **not** merely the
consequence of a 23-byte default MTU that the stack might raise; the API rejects `len > 20` outright
with `InvalidRequestException`, and `requestWrite` exposes no MTU/long-write (Prepare+Execute Write)
option. The cap is therefore **MTU-independent**. The `:writeType` option (`WRITE_TYPE_DEFAULT` vs
`WRITE_TYPE_WITH_RESPONSE`) does not change the 20-byte limit. Concretely, "long writes not
implemented" means CIQ omits the spec's own path for writing more than `ATT_MTU − 3` bytes — the
**ATT Prepare Write + Execute Write** sequence (Vol 3, Part F §3.2.9) — so even the spec's long-write
mechanism is unavailable to a CIQ app.

### A2. No MTU API in the Connect IQ SDK — verified locally (0 matches)

```
SDK="/Users/zhongl/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.3.0-2026-10-20-95888f262"
grep -ci "mtu" "$SDK/bin/api.debug.xml"   → 0
grep -ci "mtu" "$SDK/doc/method_list.html" → 0
```

No `requestMtu` / `getMtu` / `maxMtu` / connection-parameter API exists in `Toybox.BluetoothLowEnergy`.
The app cannot request, raise, or read the ATT_MTU, and cannot tune the connection interval. (Re-confirmed
by the delegated CIQ sub-agent across SDK `doc/` + `api.debug.xml`.)

### A3. Default `ATT_MTU = 23` ⇒ 20-byte single-write value (Bluetooth Core Spec)

The "23" is normative in **GATT (Vol 3, Part G)**, which defines the default ATT (Part F) delegates to
it:

> "Both GATT Client and GATT Server implementations shall support an ATT_MTU not less than the default
> value. … `Default Value … ATT_MTU … 23` (Table 5.1: LE L2CAP ATT_MTU)"
> — Core Spec, **Vol 3, Part G, §5.2.1 "ATT_MTU"**, printed p. 1518 (and Table 5.2 "MTU = 23",
> §5.2.2, p. 1518)

And the per-write payload budget is printed in the ATT PDU format tables:

> `Attribute Value | 0 to (ATT_MTU-3) | The value to be written to the attribute`
> — **Table 3.30 (ATT_WRITE_REQ, opcode 0x12), Vol 3, Part F, §3.4.5.1, printed p. 1435** — and
> identically **Table 3.32 (ATT_WRITE_CMD, opcode 0x52), §3.4.5.3, p. 1436**

**Reading:** with the default `ATT_MTU = 23`, `23 − 3 = 20` value bytes per Write Request/Command.
(ATT header = 1 opcode + 2 handle.) This is the *on-the-wire* reason 20 is the default ceiling — and
it coincides exactly with the CIQ API cap in §A1.

### A4. MTU exchange is client-initiated, once per connection; a server cannot initiate it

> "The `ATT_EXCHANGE_MTU_REQ` PDU is used by **the client** to inform the server of the client's
> maximum receive MTU size … **This request shall only be sent once during a connection by the
> client.**" — **Vol 3, Part F, §3.4.2.1, printed p. 1416**
>
> "This sub-procedure is used by **the client** … **This sub-procedure shall only be initiated once
> during a connection.**" — **Vol 3, Part G, §4.3.1 "Exchange MTU", printed p. 1488**

There is **no literal sentence** "the server shall not initiate MTU exchange"; the prohibition is
structural — `ATT_EXCHANGE_MTU_REQ` is a *Request*, and per **Vol 3, Part G §2.2** only the *client*
"initiates commands and requests"; the only server-originated PDUs are Handle Value
Notification/Indication (**Vol 3, Part F §3.4.7**). Negotiation result:

> "The server and client shall set `ATT_MTU` to the **minimum** of the Client Rx MTU and the Server Rx
> MTU." — **Vol 3, Part F, §3.4.2.2, printed p. 1416** (restated in §3.2.8 of later revisions: "Both
> devices then use the minimum of these exchanged values for all further communication.")

**Reading:** because the watch is the ATT **client**, *it* would have to initiate any MTU increase —
and per §A2 it exposes no API to do so. Our phone, as ATT **server/peripheral**, could only *answer*
an exchange the watch never sends.

> ⚠️ **Role vs. topology (and why a "clever" workaround still fails).** ATT client/server is a
> *procedure* role, not tied to central/peripheral: "The roles are not fixed to the device" (Vol 3,
> Part G §2.2, p. 1461), and per-bearer (Part F §3.2.11). In principle a device that runs its own ATT
> *client* bearer can initiate the exchange on that bearer. That does **not** help us: even if the
> phone opened a `BluetoothGatt` client against the watch and negotiated a larger MTU, our telemetry
> bytes are pushed by the **watch's** `requestWrite()`, which throws `InvalidRequestException` above 20
> bytes regardless of the negotiated MTU (§A1). The §A1 API cap binds before any MTU benefit.

### A5. "Max MTU 517" is an implementation constant, not a spec number

The brief's "max 517" does not appear in the Core Spec (a full-text search of the 5.4 PDF finds "517"
only as page/TOC numbers). The spec instead bounds the **attribute value**:

> "**The maximum length of an attribute value shall be 512 octets.**" — **Vol 3, Part F, §3.2.9 "Long
> attribute values"**

517 = 512 + 5 (the fattiest value-carrying PDU, `ATT_PREPARE_WRITE_REQ`, carries `0 to (ATT_MTU−5)`)
is the de-facto ceiling adopted by stacks, e.g. AOSP:

> `#define GATT_MAX_MTU_SIZE 517` … `#define GATT_DEF_BLE_MTU_SIZE 23`
> — AOSP `system/stack/include/gatt_api.h` ·
> https://android.googlesource.com/platform/packages/modules/Bluetooth/+/refs/heads/main/system/stack/include/gatt_api.h

Android's own docs independently cite the 512-octet attribute cap and the exact section:
"…value length exceeds the maximum attribute length of **512 bytes** (As defined in GATT max attribute
length (Bluetooth Core Specification … Volume 3, **Part F, section 3.2.9**)" — `BluetoothGattServer`.

**Reading:** the practical design target for a large single write *on a normal BLE stack* is
`min(client,max) − 3` up to 514 value bytes (512 attribute cap). **None of this is reachable from
Connect IQ**, where §A1's 20-byte API cap binds first.

### A6. Android peripheral / GATT-server side cannot set or initiate MTU — verified

The Android phone runs `BluetoothGattServer` (peripheral + GATT server). Its public API surface has
**no MTU-setting method**:

- **Current reference docs** list `BluetoothGattServer` public methods as exactly:
  `addService, cancelConnection, clearServices, close, connect, getConnectedDevices,
  getConnectionState, getDevicesMatchingConnectionStates, getService, getServices,
  notifyCharacteristicChanged, readPhy, removeService, sendResponse, setPreferredPhy` — **no
  `setMaximumMTU`**. · https://developer.android.com/reference/android/bluetooth/BluetoothGattServer
- **Historical AOSP source** (pre-Mainline) confirms the same — the only MTU surface on the server is
  the *reactive* callback: `onMtuChanged(...)` forwarding to `mCallback.onMtuChanged(device, mtu)`.
  · `BluetoothGattServer.java`, `aosp-mirror/platform_frameworks_base@pie-release`
  (`core/java/android/bluetooth/BluetoothGattServer.java`) — `public methods` list has no MTU setter.
- The server's only MTU knowledge is reactive:

> "`onMtuChanged (BluetoothDevice device, int mtu)` … **This callback will be invoked if a remote
> client has requested to change the MTU** for a given connection."
> — `BluetoothGattServerCallback` · https://developer.android.com/reference/android/bluetooth/BluetoothGattServerCallback

- The MTU **request** API lives only on the GATT *client* class:

> "`requestMtu (int mtu)` … Request an MTU size used for a given connection … data sent is truncated to
> the MTU size." — `BluetoothGatt` (client), not `BluetoothGattServer`.
> · https://developer.android.com/reference/android/bluetooth/BluetoothGatt

- **Stack-level proof (delegated, corroborated):** the IPC binder interface exposes a single MTU entry
  point and it is client-only — `void configureMTU(in int clientIf, in String address, in int mtu)`
  (`IBluetoothGatt.aidl`), implemented as `gattClientConfigureMTU(...)` (`GattService.java`); there is
  **no server-side MTU setter**. The server side of the exchange is purely reactive:
  `gatts_process_mtu_req` sets `tcb.payload_size = std::min(mtu, gatt_get_local_mtu())` (`gatt_sr.cc`),
  where `gatt_get_local_mtu()` returns the init-flag default clamped to `[23, 517]` (`gatt_utils.cc`,
  `GATT_MAX_MTU_SIZE 517`). So Android-as-peripheral *answers* an exchange with `min(client, 517)` and
  never originates one.
  · `IBluetoothGatt.aidl` / `GattService.java` / `system/stack/gatt/gatt_sr.cc` /
  `system/stack/gatt/gatt_utils.cc` (packages/modules/Bluetooth)
>
> "Starting from Android 14, the Android Bluetooth stack … requests the BLE ATT MTU to 517 bytes when
> the first GATT client requests an MTU using `BluetoothGatt#requestMtu(int)` … **The final negotiated
> value will be a minimum of the Android requested value and the remote provided value**
> (`min(517, remoteMtu)`)." — Android 14 behavior changes ·
> https://developer.android.com/about/versions/14/behavior-changes-all#mtu-set-to-517

**Reading:** the phone, as peripheral/server, can only *react* to an MTU exchange the watch initiates.
Since the watch (CIQ) cannot initiate one (§A2/§A4), the negotiated MTU stays at the default 23, and
CIQ's API caps writes at 20 regardless (§A1). Even if some future CIQ build negotiated a larger MTU,
the §A1 `InvalidRequestException` is the binding constraint.

> Note (correction to the delegated Android sub-agent): it reported `setMaximumMTU` as "does not
> exist." That is **correct for the public `BluetoothGattServer` API** in current docs and historical
> AOSP — but it is *not* because the method was "removed"; the server class never exposed a public MTU
> setter. Treat "Android peripheral cannot initiate MTU" as the verified conclusion.

---

## B. Community / first-hand reports (NOT official — separate from §A)

These are forum reports. **No verbatim Garmin *employee* statement about MTU was found**; the only
Garmin-org action is the status "Acknowledged" on the bug report. B1/B2 were read directly by me; B3 is
delegated evidence read by the CIQ sub-agent (message-ID permalinks given; the sub-agent flagged
forum search-snippet attribution as unreliable, so cite by message ID, not page).

### B1. Bug report `CIQQA-4742` — newest device still capped at 20 bytes (read directly)

> "I'm building a personal Connect IQ app on my Forerunner 965 (**API 5.2**) … The sensor requires a
> **26-byte** authentication frame … **Connect IQ throws `InvalidRequestException` for any write above
> 20 bytes**, both with `WRITE_TYPE_DEFAULT` and `WRITE_TYPE_WITH_RESPONSE`. Splitting the frame into
> 20 + 6 bytes doesn't work — the sensor discards it … **Android and iOS handle this transparently via
> ATT MTU exchange or long writes** … What would solve it: 1. Negotiate a larger ATT MTU on connection
> (or expose a `requestMtu()` call), and allow writes up to MTU − 3. 2. Support ATT Prepare Write /
> Execute Write (long writes)."
> — Bruno (physician/dev), 2026-09-28, **status: Acknowledged (CIQQA-4742)** ·
> https://forums.garmin.com/developer/connect-iq/i/bug-reports/title-request-support-ble-writes-longer-than-20-bytes-mtu-exchange-or-long-writes-blocks-cgm-sensors-on-forerunner-965

> "The CIQ implementation of BLE is **very basic**. No more than 3 services profiles etc, as well as
> **small read/write/raw data buffers**. Requesting larger read/writes have been requested a number of
> times over the years, but nothing has changed. And if it changed today, likely would only be on new
> devices." — forum regular **jim_m_58**, same thread

**Reading:** the limit persists on the newest hardware (FR965, API 5.2) → it certainly applies to
fenix 7X / API 4.x. The reporter confirms (a) both write types capped, (b) this is an MTU/long-write
feature gap, (c) it's a known, acknowledged, unimplemented request. Note his specific sensor rejected a
naïve 20+6 split — that is a *sensor-protocol* limitation (the device expects one atomic frame), not a
statement that chunking is impossible; it underscores that our **own** reassembly protocol must be
designed to tolerate splits.

### B2. Data-field author measuring exactly our pattern (read directly)

> "I use `Characteristic.requestWrite()` with writeType `WRITE_TYPE_WITH_RESPONSE`. I wait for callback
> `BleDelegate.onCharacteristicWrite()` to recall `Characteristic.requestWrite()` … **if I call
> `requestWrite()` many times without waiting callback `onCharacteristicWrite()` then an exception is
> triggered** … **`requestWrite()` allows to write 20 bytes maximum (MTU).**"
> — Loïc, "Sending many data to a device from datafield using BLE", 2024-11-07 ·
> https://forums.garmin.com/developer/connect-iq/f/discussion/390619/sending-many-data-to-a-device-from-datafield-using-ble

Measured throughput (same thread): writes **must be serialized** behind the write callback. Average
time between writes — Fenix5+ ~83 ms (with response) / ~66 ms (without response); VivoActive5 ~220 ms;
observed BLE **connection intervals**: Fenix5+ ~30 ms, VivoActive5 ~90 ms.

**Reading:** confirms 20-byte max *in a data field*, and that you cannot pipeline parallel writes —
queue them off `onCharacteristicWrite()`. At a 30–90 ms connection interval, ~1 frame/second is far
within budget.

### B3. MTU exchange lands at the default; "chunk on the peripheral" is the only answer (delegated)

> "Garmin devices support MTU max. size 20 only …" and "Negotiating MTU size works properly … It always
> results to MTU=20 [i.e. 20-byte payload]" — **CYBERMAN54**, 2023-08-17 ·
> https://forums.garmin.com/thread/1658608 (and /1658657, /1658648: "…the sensor application must chunk
> it's payload…")

> "…they'd only planned on the BLE to be used with sensors (Power, HRM, etc)" — **jim_m_58**, 2021-06-02
> · https://forums.garmin.com/thread/1269183

**Inbound-direction red herring (do not misread as a write workaround).** Some posts in these threads
claim >20-byte BLE *messages* — but they concern **inbound notifications** (server→watch), not our
outbound `requestWrite`, and the strongest such claim (CYBERMAN54, "…not truncated, neither chunked…
messages longer than 20 bytes", 2022-06-23 · https://forums.garmin.com/thread/1443557) was effectively
**retracted by its own author**, whose later 2024 report describes receiving the data in "20-byte
blocks." jim_m_58's reply there: "UUID doesn't matter… hope what you need is in the first 20 or so
bytes" · https://forums.garmin.com/thread/1443540. Net: **no credible first-hand report of a CIQ single
write or read exceeding 20 bytes** in either direction.

Per the CIQ sub-agent's sweep: **zero Garmin staff statements on MTU**; the only Garmin-org response is
`ConnectIQTeam` → "Acknowledged CIQQA-4742". No thread on these topics has an accepted/suggested answer;
they all resolve to "chunk at the application layer."

**Reading:** consistent with §A — CIQ BLE stays at the default MTU and offers no larger write. (These
are community claims, attributed to named regulars but **not** staff, and partly unverifiable by me.
Forum search-snippet attribution here is **off by one message** (e.g. the "MTU max. size 20" quote is
message **1658608**, not the 1658609 the search index suggests), so cite these by **message ID + date**,
never by page.)

---

## C. Practical maximum for CIQ → Android NUS, in practice

| Quantity | Value | Basis |
|---|---|---|
| Max bytes per single `requestWrite()` | **20** — hard, `InvalidRequestException` above it | §A1 (official), §B1/§B2 (community) |
| Can CIQ raise it via MTU? | **No** — no MTU API; API cap is MTU-independent | §A1, §A2, §A4 |
| Can the Android peripheral raise it? | **No** — no public server MTU API; reactive `onMtuChanged` only | §A6 |
| Parallel/pipelined writes | **No** — must serialize behind `onCharacteristicWrite()` | §B2 |
| Writes/sec (realistic) | ≈ one per connection interval (Fenix5+ ~30 ms → ~33/s ceiling) | §B2 |
| Bytes/sec ceiling (write-without-response) | on the order of hundreds of B/s (far above 1 Hz needs) | §B2 |
| Simulator validation | **Impossible** — BLE bridge bug `CIQQA-4692` | project AGENTS.md / prior note |

For a **1 frame/second** telemetry stream, the 20-byte ceiling and the serialized-write requirement are
both easily satisfied; throughput is not the constraint — **frame sizing** is.

---

## D. Verdict for our design

1. **Budget every frame at ≤20 bytes per `requestWrite()`.** Treat 20 as an **absolute** ceiling, not a
   default that could grow: the CIQ API throws `InvalidRequestException` for `len > 20` regardless of
   negotiated MTU (§A1), and there is no MTU/connection-parameter API to change it (§A2).
2. **There is NO supported path to a larger single write** on fenix 7X / API 4.x (or even FR965 /
   API 5.2). It is an acknowledged, unimplemented feature gap (`CIQQA-4742`), and any future change
   "would likely only land on new devices" (§B1) — do not design against it.
3. **If a frame must exceed 20 bytes, fragment it ourselves.** Recommended NUS payload framing inside
   the 20-byte window:
   - `byte 0`: `seq` (0–255) or `flags`, `byte 1`: `totalLen`/`index`, bytes 2..19: data slice.
   - Reassemble on the Android side keyed by `seq`; tolerate out-of-order/lost fragments (a single
     dropped fragment should drop only that logical frame, not desync the stream).
   - **Serialize writes:** issue the next `requestWrite()` only from `onCharacteristicWrite()`; calling
     it again early throws (§B2). Use `WRITE_TYPE_DEFAULT` (write-without-response) for higher rate, or
     `WRITE_TYPE_WITH_RESPONSE` if you need delivery confirmation per fragment.
   - Prefer keeping the whole frame ≤20 bytes (a 1 Hz telemetry frame almost always fits) so you can
     avoid fragmentation logic entirely.
4. **What a larger payload would depend on (none available to us today):** (i) a Garmin firmware/API
   exposing MTU or long writes, on a device that gets it; (ii) the ATT client (the watch) initiating
   MTU exchange — which CIQ gives no way to do; (iii) the Android peripheral, which cannot initiate
   either (§A6). All three are outside our control, so **design to 20 bytes.**
5. **Validate on a real fenix 7X.** The simulator's BLE bridge is broken (`CIQQA-4692`); only on-device
   testing confirms write delivery and timing.

**One-line answer:** Yes — the 20-byte write limit is effectively hard for a Connect IQ central; budget
frames at ≤20 bytes per write and do all "bigger-than-20" handling as application-layer chunking; there
is no supported path to a larger single write.

---

## Sources

**Official — Connect IQ / Garmin**
- `Toybox.BluetoothLowEnergy.Characteristic` (requestWrite, "long writes … `InvalidRequestException`") —
  https://developer.garmin.com/connect-iq/api-docs/Toybox/BluetoothLowEnergy/Characteristic.html ; also
  `.../Descriptor.html`.
- Local SDK 9.3.0 grep (0 `mtu` matches): `$SDK/bin/api.debug.xml`, `$SDK/doc/method_list.html`,
  `$SDK="/Users/zhongl/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.3.0-2026-10-20-95888f262"`.

**Official — Bluetooth Core Specification (v5.4)**
- Default `ATT_MTU = 23`: Vol 3, Part G, §5.2.1 (Table 5.1) & §5.2.2 (Table 5.2).
- Write value = `ATT_MTU − 3`: Vol 3, Part F, Tables 3.30 (§3.4.5.1) & 3.32 (§3.4.5.3).
- MTU exchange client-only, once: Vol 3, Part F §3.4.2.1; Vol 3, Part G §4.3.1; min(client,server):
  Part F §3.4.2.2.
- Max attribute value = 512: Vol 3, Part F §3.2.9.
- PDF: https://www.bluetooth.org/DocMan/handlers/DownloadDoc.ashx?doc_id=556599 ; HTML:
  https://www.bluetooth.com/wp-content/uploads/Files/Specification/HTML/Core-54/out/en/host/attribute-protocol--att-.html

**Official — Android / AOSP**
- `BluetoothGattServer` (no MTU setter; 512-byte/§3.2.9 note) —
  https://developer.android.com/reference/android/bluetooth/BluetoothGattServer
- `BluetoothGattServerCallback.onMtuChanged` (reactive) —
  https://developer.android.com/reference/android/bluetooth/BluetoothGattServerCallback
- `BluetoothGatt.requestMtu` (client-side) —
  https://developer.android.com/reference/android/bluetooth/BluetoothGatt
- Android 14 behavior change (`min(517, remoteMtu)`) —
  https://developer.android.com/about/versions/14/behavior-changes-all#mtu-set-to-517
- AOSP `gatt_api.h` (`GATT_MAX_MTU_SIZE 517`, `GATT_DEF_BLE_MTU_SIZE 23`),
  `system/stack/gatt/gatt_sr.cc` (`gatts_process_mtu_req` → `min(mtu, gatt_get_local_mtu())`),
  `system/stack/gatt/gatt_utils.cc` (`gatt_get_local_mtu()`), and `IBluetoothGatt.aidl` /
  `GattService.java` (`configureMTU(clientIf,…)` → `gattClientConfigureMTU` only) —
  https://android.googlesource.com/platform/packages/modules/Bluetooth ; historical framework
  `BluetoothGattServer.java` at `aosp-mirror/platform_frameworks_base@pie-release` (no MTU setter).

**Community / first-hand (NOT official)**
- Bug report `CIQQA-4742` (Acknowledged) —
  https://forums.garmin.com/developer/connect-iq/i/bug-reports/title-request-support-ble-writes-longer-than-20-bytes-mtu-exchange-or-long-writes-blocks-cgm-sensors-on-forerunner-965
- "Sending many data to a device from datafield using BLE" (Loïc, 2024-11-07) —
  https://forums.garmin.com/developer/connect-iq/f/discussion/390619/sending-many-data-to-a-device-from-datafield-using-ble
- CYBERMAN54 / jim_m_58 MTU thread (delegated; cite by message ID, attribution off-by-one) —
  https://forums.garmin.com/thread/1658608 , /1658657 , /1658648 , /1269183 ; inbound-notification
  thread (claim later retracted) — /1443557 , /1443540
