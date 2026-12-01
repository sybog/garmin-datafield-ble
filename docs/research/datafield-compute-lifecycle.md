# Does a data field's `compute()` keep running when its data page is NOT displayed?

**Research date:** 2026-12-01
**Target:** BLE data field for fenix 7X (Connect IQ API 4.x, SDK 9.3.0). Must push ~1 BLE packet/second
to a phone for the *whole* activity, regardless of which data page is on screen.
**Core question:** Is `compute()` (and `onUpdate()`) paused for a *hidden* data field during an activity?

---

## TL;DR verdict

**(c) Undocumented-as-a-guarantee, but strongly supported by official docs + unanimous community
first-hand reports → design is expected to work, and MUST be confirmed on a real fenix 7X.**

- The official API doc states `compute()` "is called once per second" with **no visibility qualifier**,
  and separately ties `onUpdate()` to the field being *displayed*. Garmin's own UX guide states data
  fields "are not guaranteed to be visible during a workout" yet must still record metrics "up to once
  a second" — which only makes sense if `compute()` keeps running while hidden.
- Multiple long-time Connect IQ experts (jim_m_58, flowstate) and a Garmin-QA-acknowledged bug report
  state plainly: **`compute()` runs even when the field is not displayed; `onUpdate()` runs only while
  visible.**
- **No verbatim statement from a Garmin *employee* was found** in the official docs or forum. The
  "always called when hidden" claim is carried by the unconditional API wording + top community
  developers + a bug report, not by an explicit staff sentence. That single gap is why the verdict is
  (c) and not (a).
- A per-second BLE stream driven from `compute()` is the **standard, intended pattern** for this exact
  use case (confirmed by open-source BLE data fields and the "send live data to a phone over BLE"
  threads). The known simulator BLE bridge bug (`CIQQA-4692`) and the simulator-only `compute()`-pause
  bug (`CIQQA-3783`) mean **the simulator cannot validate this — only a real device can.**

**Fallback warning:** the Connect IQ **Background module is NOT a per-second fallback** — background
temporal events fire **at most every 5 minutes** and run **at most 30 seconds each** (see Fallbacks).

---

## A. Officially documented facts

Sources: local SDK 9.3.0 docs (`/Users/zhongl/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.3.0-2026-10-20-95888f262/doc`) and the matching developer.garmin.com pages.

### A1. `compute()` is described as "once per second", with no visibility condition

> "A DataField is a special View that automatically provides Activity.Info **once per second** via the
> `compute()` method."
> — `Toybox/WatchUi/DataField.html` (Overview) · https://developer.garmin.com/connect-iq/api-docs/Toybox/WatchUi/DataField.html

> "`compute(info)` — Retrieve Activity.Info in a DataField. **This method is called once per second**
> and automatically provides Activity.Info to the DataField object for display or additional
> computation."
> — `Toybox/WatchUi/DataField.html` (Instance Method Details) · same URL

> "Just like in a DataField, a SimpleDataField automatically provides Activity.Info **once per second**
> via the `compute()` method."
> — `Toybox/WatchUi/SimpleDataField.html` (Overview) · https://developer.garmin.com/connect-iq/api-docs/Toybox/WatchUi/SimpleDataField.html

**Reading:** the "once per second" wording is unconditional. The docs never say "once per second *while
displayed*". (This is suggestive, not a literal "even when hidden" sentence — see the gap in §B.)

### A2. `onUpdate()` is the method tied to *display*; `compute()` and `onUpdate()` are asynchronous

> "**Note:** The system will call the `onUpdate()` method inherited from View **when a Data Field is
> displayed by the system**. Because `compute()` and `onUpdate()` are asynchronous, there is no
> guarantee that `compute()` will be called before `onUpdate()`. For this reason, variables should
> never be initialized in `compute()`."
> — `Toybox/WatchUi/DataField.html` and `Toybox/WatchUi/SimpleDataField.html` (both carry this note)

> "The `View.onUpdate()` method call will be made **every time the data field needs to update**."
> — Connect IQ Basics › App Types · https://developer.garmin.com/connect-iq/connect-iq-basics/app-types/

**Reading:** Garmin explicitly scopes `onUpdate()` to "displayed" / "needs to update". The contrast with
the unconditional `compute()` wording is the documented basis for "`compute()` = background-capable,
`onUpdate()` = visible-only".

### A3. Official UX guide: data fields are *not guaranteed visible* yet still record ~1 Hz

> "Because data fields are placed in a page loop, **they are not guaranteed to be visible during a
> workout.** If you want to alert the user to an event, you can push a full-page alert to the screen."
> — User Experience Guidelines › Data Fields · https://developer.garmin.com/connect-iq/articles/user-experience-guidelines/Data_Fields.html

> "Data fields can define and record up to 16 metrics in an activity file. These metrics can be recorded
> **up to once a second** as part of the activity…"
> — same page

**Reading:** Garmin acknowledges the field will frequently be off-screen during a workout, and still
expects it to record once-per-second metrics. Recording happens from `compute()`, so this is the
strongest *official* (if indirect) support for continuous hidden `compute()`.

### A4. BLE is an intended, supported capability of data fields

> "Your data field can compute new metrics, **read data from sensors over ANT or Bluetooth Low
> Energy**, show alerts, and record information to Garmin Connect."
> — UX Guidelines › Data Fields · URL above

> API matrix: `Toybox.BluetoothLowEnergy` → **Data Field ✓**, since **API 3.1.0**.
> — App Types · https://developer.garmin.com/connect-iq/connect-iq-basics/app-types/

**Reading:** a BLE data field is a first-class, sanctioned design (not a hack). fenix 7X supports
`BluetoothLowEnergy` (see `Toybox/BluetoothLowEnergy` device support list).

---

## B. Garmin staff / official QA statements

**Honest gap:** no sentence authored by a *Garmin employee* that says "compute() runs while hidden" was
located in the API docs, the guides, or the developer forum. What exists at the official level:

- **Garmin QA acknowledged bug `CIQQA-3783`** — "DataField.compute is not being called while
  DataFieldAlert is displayed **in the simulator**". The report body states the *real-device* behavior as
  established fact and that it is well-known:
  > "On a **real device** the `compute()` function of the DataField is **always being called** (this is
  > repeated many times on the forum for the simple use case when the user has multiple pages and the
  > datafield is not on the active page). Of course this is also the case when a DataFieldAlert is being
  > shown (otherwise we would have gaps in the data recorded by the datafield)."
  > — https://forums.garmin.com/developer/connect-iq/i/bug-reports/bug-datafield-compute-is-not-being-called-while-datafieldalert-is-displayed-in-the-simulator
  > **Caveat:** the *report author* is a community member; Garmin's role was *acknowledging* the
  > simulator-only bug. So this is "community report that Garmin accepted as a simulator defect", which
  > *indirectly* confirms the real-device "always called" behavior is the accepted contract.

**Treat the "compute() always runs" guarantee as: official API wording + Garmin-QA-acknowledged bug
behavior + community consensus — not an explicit staff quote.** This is the only reason the verdict is
(c) rather than (a).

---

## C. Community first-hand reports (forum)

> **jim_m_58** (top Connect IQ contributor), 2019-11-18, reply marked *verified*:
> "You want to do all your calculations in `compute()` as **that runs even when your DF isn't being
> displayed**. If you do it in `onUpdate()`, that only runs when the DF is visible."
> — "Datafield app needs to always compute data" · https://forums.garmin.com/developer/connect-iq/f/discussion/207175/datafield-app-needs-to-always-compute-data

> **flowstate**, 2021-09-22, replying to "Is compute() called for a datafield when not shown on current
> data screen?":
> "Pretty sure that it is, otherwise data fields that compute lap or activity average data (for example)
> would not work, as well as any data field that is supposed to record measured and/or computed data to a
> FIT file (once per second)."
> — https://forums.garmin.com/developer/connect-iq/f/discussion/274326/is-compute-called-for-a-datafield-when-not-shown-on-current-data-screen

> **flowstate**, 2025-01-27 ("Smart recording vs. 1s vs. compute() in a DataField"):
> "The big difference between `compute()` and `onUpdate()` is that **`compute()` is guaranteed to be
> called (roughly \*) once per second, regardless of whether your data field is visible or not.**
> `onUpdate()` is only called while your data field is visible, roughly once per second."
> — https://forums.garmin.com/developer/connect-iq/f/discussion/402093/smart-recording-vs-1s-vs-compute-in-a-datafield
> (* the same post flags "roughly": the tick is ~1 Hz, not an exact metronome — see C-counter.)

**BLE-specific first-hand report (directly on point for our design):**

> **Sven**, 2025-05-16 ("Sharing of one BLE Device possible for multiple Datafields"):
> "The first data field will connect, and **keeps the BLE connection active during it is in background.**"
> (i.e. a hidden data field does *not* tear down its BLE link; its BLE session keeps running.)
> — https://forums.garmin.com/developer/connect-iq/f/discussion/411868/sharing-of-one-ble-device-possible-for-multiple-datafields

### C-counter. Reports that *look* like "compute() pauses when hidden" — and why they don't refute it

- **Kronos, 2019-11-18** (same thread as jim_m_58 above): "when the datafield is not on the current
  page … the power value is not fetched so the data computed is wrong." → **Root cause was doing the
  work in `onUpdate()`, not `compute()`** (jim_m_58's reply). Not a `compute()` pause.
- **takura87, 2017-05-24** ("Compute() not called if on other screen…"): suspected `compute()` was
  "not called **or aborted before regularly completing** when the data field is not displayed", noting
  "it's a very computation intensive app." A reply clarifies the real rule: *"it's `onUpdate()` that
  gets called every second when the field is visible, and not called when it's not."*
  → This is best read as **CPU-starvation of an over-budget `compute()`**, not a visibility pause.
  Design consequence: keep `compute()` cheap (do only the BLE send + light bookkeeping).
  — https://forums.garmin.com/developer/connect-iq/f/discussion/5139/compute-not-called-if-on-other-screen-and-data-field-not-visible
- **trudelta, 2026-10-24** ("Data field compute() may not be called a 1Hz?", *Not Answered*): suspects
  `compute()` is called **faster than 1 Hz** on an Edge real device.
  → Reinforces "≈1 Hz, not exact". Design consequence: **timestamp your packets yourself** (e.g.
  `System.getTickTime()`/`Time.gregorianToGtc`) and pace the BLE send off an internal clock instead of
  assuming each `compute()` == exactly 1.000 s.
  — https://forums.garmin.com/developer/connect-iq/f/discussion/446764/data-field-compute-may-not-be-called-a-1hz

**Net:** every apparent counter-example resolves to either (i) work mistakenly placed in `onUpdate()`,
(ii) CPU budget starvation of a heavy `compute()`, or (iii) simulator-only defects — none shows a
*healthy* `compute()` being paused because the page is hidden.

---

## D. Open-source data fields that rely on this behavior

- **ray0711/BTHomeIQ** — "ConnectIQ datafield for displaying and recording BTHome temperature
  broadcasts" (BLE). Built on `SimpleDataField`; its `compute()` reads whatever the async BLE delegate
  last received and is documented as being "called repeatedly during activities."
  — https://github.com/ray0711/BTHomeIQ
  — https://deepwiki.com/ray0711/BTHomeIQ/3.1-data-field-implementation ("Garmin's Connect IQ framework
  calls this method repeatedly during activities…", "compute() and onUpdate() are asynchronous with no
  guarantee of ordering").
- **mladimatija/garmin-treadmill-ftms-field** — Connect IQ data field that maintains a Bluetooth (FTMS)
  connection to a treadmill throughout the workout ("stays out of the way", commands only while the
  activity timer runs).
  — https://github.com/mladimatija/garmin-treadmill-ftms-field
- **Design-pattern thread** "Send live Activity data to a smartphone through BLE" (2020-08-17) — for the
  exact watch→phone-over-BLE architecture, the stated options are **"a Data Field or a Background
  process"**, i.e. a data field is the expected continuous path (a background process cannot do 1 Hz —
  see Fallbacks).
  — https://forums.garmin.com/developer/connect-iq/f/discussion/235496/send-live-activity-data-to-a-smartphone-through-ble

**Reading:** shipping BLE data fields structure themselves around `compute()` running continuously for
the activity's duration, including while off-screen.

---

## E. Sub-questions

### E1. Does `compute()` keep running when the watch display sleeps (auto-off) mid-activity?
**Status: not explicitly documented; strongly implied; needs device test.**
- The activity itself keeps recording while the backlight/display auto-off sleeps (this is normal
  Garmin activity behavior), and `compute()` is fed by the activity's per-second `Activity.Info` tick,
  not by the display. The official "record up to once a second" expectation (§A3) necessarily spans
  display-off periods, or every activity recorded with the screen asleep would have data gaps — which
  does not happen.
- No doc sentence addresses the display-auto-off moment for data fields specifically. (The "Check if AOD
  is enabled / Screen is off" material, `System.getDisplayMode()` / `DISPLAY_MODE_OFF`, is about
  *watch faces*' always-on-display, not activity data fields —
  https://forums.garmin.com/developer/connect-iq/f/discussion/414283/check-if-aod-is-enabled-screen-is-off)
- **Action:** verify on-device that BLE packets keep flowing through a backlight-off window (e.g. a 5-min
  run with display timeout set short, capture packets on the phone).

### E2. Do `onUpdate()` vs `compute()` differ in scheduling (the docs call them asynchronous)?
**Status: officially documented.**
- They are asynchronous with **no ordering guarantee**; never initialize state in `compute()` (do it in
  `initialize()`). (§A2, DataField/SimpleDataField note.)
- `onUpdate()` is the **visible-only**, draw-time callback; `compute()` is the per-second data callback.
  → For a hidden field, put the BLE send in **`compute()`**, never in `onUpdate()`.

### E3. Is there a documented statement that ALL configured data fields are computed (vs only visible)?
**Status: not verbatim in official docs; community-supported.**
- No official sentence says "every data field configured in the activity is computed regardless of page."
- The official building blocks are: `compute()` "once per second" (§A1) + fields "not guaranteed to be
  visible" but still record ~1 Hz (§A3). The explicit "all configured fields compute even when not on
  the current page" phrasing is community (flowstate/jim_m_58, §C) and the QA-acknowledged bug (§B).
- Practical corollary from the BLE thread (§C): multiple data fields can each hold their own BLE
  connection simultaneously, which only works if each configured field's code keeps running.

---

## F. Verdict for our design + fallback options

### Verdict
**Per-second streaming from a hidden data field: (c) undocumented-as-an-explicit-guarantee, but
expected-to-work and standard practice → MUST be confirmed on a real fenix 7X before committing.**

Why not (a): no Garmin-staff sentence guarantees it; the simulator cannot prove it (BLE bridge bug
`CIQQA-4692` blocks `onConnectedStateChanged`; `CIQQA-3783` pauses `compute()` only in the simulator).
Why not (b): no credible report shows a *healthy, cheap* `compute()` pausing merely because the page is
hidden; official wording + UX guide + unanimous community + shipping OSS all point the other way.

**Design rules implied by the evidence:**
1. Do the BLE send and all state in **`compute()`**, not `onUpdate()` (§A2, §C).
2. Keep `compute()` **cheap** — heavy `compute()` risks budget starvation/abort (takura87, §C-counter).
   If needed, do parsing/IO in the BLE delegate callbacks and have `compute()` only assemble + send.
3. **Pace yourself**: don't assume exactly 1 Hz; timestamp with `System.getTickTime()` and send on your
   own cadence (trudelta, §C-counter; flowstate's "roughly").
4. Initialize state in `initialize()`, never in `compute()` (§A2).
5. Expect the BLE **connection to persist while hidden** (Sven, §C) — design for one persistent
   connection for the whole activity.

### Required device test (the decisive step)
Per `AGENTS.md`, BLE cannot be validated in the simulator. On a real fenix 7X:
- Configure an activity with **≥2 data pages**; put the BLE field on page 1, add a native field page 2.
- Start the activity, swipe to the **other** page, and confirm on the phone that packets keep arriving
  ~1/s (and keep arriving through a display auto-off window — §E1).
- Capture results via the phone side (and, if needed, `mtp-getfile` of `CIQ_LOG.YML` for crashes —
  `System.println` does not appear there).
- Also test the **`-r` (release)** build: `debugLog()`/scan logging is debug-only and its cost could
  itself trip the CPU-budget concern (§C-counter).

### Fallback options (and why the obvious one fails)
- **Background module (`Toybox.Background`) — NOT a per-second fallback.**
  > "Temporal events can fire **at most every 5 minutes**, and will run **at most 30 seconds each** time
  > it runs." … "Background services have a 32 KB heap."
  > — FAQ "How do I create a Connect IQ Background Service?" ·
  > local: `doc/docs/Connect_IQ_FAQ/How_Do_I_Create_a_Connect_IQ_Background_Service.html` ·
  > https://developer.garmin.com/connect-iq/faq/how-do-i-create-a-connect-iq-background-service/
  A 5-min/30-s cadence cannot drive 1 Hz BLE streaming. Background is for periodic polling (e.g.
  weather), not live streaming. Do **not** plan on it as the streaming engine.
- **Device app (full app) instead of a data field** — a device app fully controls its own loop/timers and
  BLE, and is the documented "most powerful" type (§App Types), but it **replaces** the native activity
  experience (user would run *your* app, not the built-in Run/Cycle), which the requirement ("whole
  activity, whatever page") explicitly wants to avoid.
- **Keep the field on a visible page** — trivially guarantees `onUpdate()` too, but does not solve the
  "any page" requirement and does not help with display auto-off; only a mitigation, not a fix.
- **FitContributor + Connect IQ Mobile SDK** — recording custom metrics is well supported (§A3), but the
  Mobile SDK does not give a phone app a live 1 Hz activity-data feed (per the 2020 BLE thread §D), so
  it is not a streaming transport.

**Conclusion:** the data field's `compute()` loop *is* the mechanism. Confirm it survives hidden pages +
display auto-off on the real fenix 7X; if (and only if) the device test shows `compute()` stalls while
hidden, escalate to a device app — there is no background-module substitute for 1 Hz.

---

## Sources

### Official (local SDK 9.3.0 doc root: `…/connectiq-sdk-mac-9.3.0-2026-10-20-95888f262/doc`)
- `Toybox/WatchUi/DataField.html` — compute "once per second"; onUpdate-when-displayed; async note.
  https://developer.garmin.com/connect-iq/api-docs/Toybox/WatchUi/DataField.html
- `Toybox/WatchUi/SimpleDataField.html` — same "once per second" + async note.
  https://developer.garmin.com/connect-iq/api-docs/Toybox/WatchUi/SimpleDataField.html
- `docs/Connect_IQ_Basics/App_Types.html` — onUpdate "every time … needs to update"; BLE ✓ for Data Field (API 3.1.0).
  https://developer.garmin.com/connect-iq/connect-iq-basics/app-types/
- `docs/User_Experience_Guidelines/Data_Fields.html` — "not guaranteed to be visible during a workout"; record "up to once a second"; BLE/ANT allowed.
  https://developer.garmin.com/connect-iq/articles/user-experience-guidelines/Data_Fields.html
- `docs/Connect_IQ_FAQ/How_Do_I_Create_a_Connect_IQ_Background_Service.html` — temporal events ≥5 min, ≤30 s, 32 KB heap.
  https://developer.garmin.com/connect-iq/faq/how-do-i-create-a-connect-iq-background-service/

### Forum — community first-hand (no Garmin-employee quote found)
- 207175 "Datafield app needs to always compute data" (Kronos Q; **jim_m_58** verified A, 2019-11-18):
  https://forums.garmin.com/developer/connect-iq/f/discussion/207175/datafield-app-needs-to-always-compute-data
- 274326 "Is compute() called … when not shown…" (trudelta Q; **flowstate** A, 2021-09-22):
  https://forums.garmin.com/developer/connect-iq/f/discussion/274326/is-compute-called-for-a-datafield-when-not-shown-on-current-data-screen
- 402093 "Smart recording vs. 1s vs. compute()" (**flowstate**, 2025-01-27):
  https://forums.garmin.com/developer/connect-iq/f/discussion/402093/smart-recording-vs-1s-vs-compute-in-a-datafield
- 411868 "Sharing of one BLE Device … multiple Datafields" (Sven, 2025-05-16 — BLE link persists in background):
  https://forums.garmin.com/developer/connect-iq/f/discussion/411868/sharing-of-one-ble-device-possible-for-multiple-datafields
- Bug report (CIQQA-3783, simulator-only) — real-device "compute() always called":
  https://forums.garmin.com/developer/connect-iq/i/bug-reports/bug-datafield-compute-is-not-being-called-while-datafieldalert-is-displayed-in-the-simulator
- 5139 "Compute() not called if on other screen…" (takura87, 2017-05-24 — CPU-starvation nuance):
  https://forums.garmin.com/developer/connect-iq/f/discussion/5139/compute-not-called-if-on-other-screen-and-data-field-not-visible
- 446764 "compute() may not be called at 1Hz?" (trudelta, 2026-10-24 — frequency ≠ exact 1 Hz):
  https://forums.garmin.com/developer/connect-iq/f/discussion/446764/data-field-compute-may-not-be-called-a-1hz
- 235496 "Send live Activity data to a smartphone through BLE" (2020-08-17 — design pattern):
  https://forums.garmin.com/developer/connect-iq/f/discussion/235496/send-live-activity-data-to-a-smartphone-through-ble

### Open source
- ray0711/BTHomeIQ: https://github.com/ray0711/BTHomeIQ · https://deepwiki.com/ray0711/BTHomeIQ/3.1-data-field-implementation
- mladimatija/garmin-treadmill-ftms-field: https://github.com/mladimatija/garmin-treadmill-ftms-field

### Method note / reliability
Forum reply bodies are lazy-loaded; some reply text was obtained via search-engine passages and
browser renders, and one bug-report page resisted full render (its key sentence was captured from the
static read). Quotes above are reproduced as captured; verify before quoting externally. The single
weakest point in this whole file is the **absence of a Garmin-employee statement** — that is the reason
the verdict is (c) and the device test is mandatory.
