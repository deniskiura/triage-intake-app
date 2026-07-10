# Triage Intake App

A Flutter app for paramedics to log patient triage records in the field, built
around one hard rule: **a record is never lost, no matter what the network is
doing.** Submitting writes to local storage first and returns in milliseconds;
getting the data to the server is a background job that takes care of itself.

Demo of the offline flow: [demo.gif](docs/demo.gif) *(recorded in Airplane
Mode — records queue locally, then upload on their own when the network
returns).*

## How it's put together

```
lib/
├── main.dart                  # boots Hive, opens the store, injects it
└── src/
    ├── app.dart               # MaterialApp + lifecycle hooks for the sync engine
    ├── models/
    │   └── triage_record.dart # immutable record + hand-written Hive adapter
    ├── data/
    │   ├── triage_store.dart        # TriageStore interface + Hive implementation
    │   ├── triage_api.dart          # TriageApi interface + mock server
    │   └── connectivity_service.dart# thin seam over connectivity_plus
    ├── sync/
    │   └── sync_engine.dart   # the offline queue — plain Dart, no Flutter imports
    ├── state/
    │   ├── providers.dart     # Riverpod wiring
    │   └── triage_submitter.dart
    ├── ui/
    │   ├── home/              # record list, sync status strip, FAB entry point
    │   └── intake/            # bottom-sheet intake form — knows nothing about Hive
    └── utils/
        └── validators.dart    # pure validation functions
```

The layering is strict on purpose. The UI talks to Riverpod providers. The
providers hand out three interfaces — `TriageStore`, `TriageApi`,
`ConnectivityService` — and nothing above the data layer knows which
implementation it's holding. That's not just tidiness: the entire test suite
runs against an in-memory store, a scripted fake API and a fake connectivity
feed, and the widgets can't tell the difference.

**State management** is Riverpod. The record list and sync status reach the UI
as streams (`StreamProvider`), so the screen re-renders when the data changes
and never has to poll or refresh anything.

**Persistence** is Hive. It's a small, fast, pure-Dart key-value store, which
is a good fit for what is essentially a write-ahead log of records. I wrote
the `TypeAdapter` by hand rather than pulling in `hive_generator` +
`build_runner` — for one small model, codegen costs more in moving parts than
it saves in typing.

## How the sync queue works

The interesting part lives in [`sync_engine.dart`](lib/src/sync/sync_engine.dart).

**Submit never touches the network.** When the paramedic hits Submit, the
record is validated, written to Hive with `syncState: queued`, and the form
clears. That local write is the entire critical path — it behaves identically
with full signal or in a tunnel. The engine is then *nudged*, not awaited.

**The engine drains the queue whenever something suggests it should.** Four
triggers, all funnelling into the same `sync()` method:

1. a new record was just enqueued,
2. connectivity was restored (via `connectivity_plus` — this is the
   airplane-mode-off moment),
3. the app came back to the foreground (timers and platform streams can be
   throttled in the background, so resume re-checks the queue),
4. a backoff timer fired after a failed attempt.

`sync()` is guarded against re-entry, so overlapping triggers collapse into
one drain instead of double-uploading. The drain takes the pending records
oldest-first (FIFO — a P5 logged before a P1 still uploads first; ordering is
about arrival, priority is clinical data, and reordering uploads would buy
nothing since the whole queue drains anyway), pushes each through
`POST /api/v1/triage`, and marks them `synced` as the server accepts them.
Records submitted *while* a drain is running are picked up before it finishes.

**Failure handling distinguishes two very different problems:**

- *Server said no* (an HTTP 5xx, simulated here): the record is marked
  `failed`, its attempt count goes up, and a retry timer is scheduled with
  exponential backoff (3s, 6s, 12s… capped at 30s). One bad record doesn't
  block the rest of the queue.
- *Never reached the server* (network dropped mid-flight): the record goes
  back to `queued` with no blame attached, the engine flips to offline mode,
  and the connectivity listener takes it from there.

**Crash safety:** if the app is killed mid-upload, a record can be left
stranded in `syncing`. On startup the engine sweeps those back to `queued`, so
they go out on the next drain. Worst case, the server sees the same record
twice — each record carries a client-generated UUID precisely so a real
backend could dedupe idempotently.

Every state transition is written back to Hive and flows to the UI through the
store's watch stream, which is why you can watch each record's status chip
walk from "Pending" through "Uploading" to "Submitted" in real time.

## The mock server

The brief allows simulating the backend, so `MockTriageApi` stands in for
`POST /api/v1/triage`: every call takes 2 seconds, and the bug-report icon in
the app bar toggles "chaos mode", where half of all calls fail with a
simulated 500. That toggle is how you demo the retry/backoff path live without
editing code. Swapping in a real client later means implementing the
`TriageApi` interface and changing one provider.

## Running it

You'll need a recent Flutter SDK (this was built and tested on Flutter 3.44)
and a device or emulator.

```
flutter pub get
flutter run
```

Tests:

```
flutter test
```

The suite covers the validators, the model's Hive round-trip, the mock API,
and — most importantly — the sync engine: offline queueing, auto-drain on
reconnect, FIFO ordering, retry with backoff, requeue on mid-flight network
loss, re-entrancy, and crash recovery. There are also widget tests proving the
form blocks invalid input and that an airplane-mode submission lands in the
local queue without touching the network.

## Reproducing the demo

1. Launch the app, turn on Airplane Mode.
2. Tap **New patient** and submit a record or three — each saves instantly,
   the sheet closes back to the list, the status strip reads *"Offline — N
   record(s) saved, will upload automatically"*, and each row wears a
   "Pending" chip.
3. Turn Airplane Mode off. Within a moment the engine notices, the strip
   flips to *"Uploading…"*, and each chip walks from "Pending" through
   "Uploading" to a green "Submitted". No taps required.
4. For the failure path: enable chaos mode (bug icon, top right) and submit a
   few records — you'll see some fail, wait out their backoff, and get through
   on a retry.

## Things I'd do next with more time

- Real backend + auth, with server-side idempotency on the record UUID.
- Encrypt the Hive box (`HiveAesCipher`) — patient data at rest deserves it,
  with the key in the platform keystore.
- Batch uploads (the API contract here is one POST per record).
- A proper background sync via WorkManager/BGTaskScheduler so the queue can
  drain even when the app is closed, not just backgrounded.
