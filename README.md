# FieldVisitTracker

An offline-first SwiftUI app for the ID8NXT Mobile Application Developer assignment. Field staff can record shop visits without a connection, review today’s activity and retry uploads.

[Watch the simulator demo (MP4)](docs/FieldVisitTracker.mp4)

The recording uses sample shops and scripted connectivity changes in a separate simulator build. Watch Corner Market move from Pending while offline to Failed on the first upload, then to Synced after retry. The regular app monitors the device network and starts without sample visits.

| Daily summary | Log a visit | Visit details | Date picker |
|:---:|:---:|:---:|:---:|
| ![Summary and visit list](docs/dashboard.png) | ![Shop form with optional photo](docs/form.png) | ![Visit and sync information](docs/details.png) | ![History calendar](docs/calendar.png) |

## Run locally

Run `./run.sh` from the project directory to build, install and launch on the iPhone 17 Pro simulator. For another installed model, use `./run.sh "iPhone 17"`. The script uses Xcode at /Applications/Xcode.app by default and the Python 3 supplied with the developer tools.

Open `FieldVisitTracker.xcodeproj` in Xcode 26.2, select the FieldVisitTracker scheme and choose an iOS 17.6 or newer simulator. Press Command-R to run or Command-U to test. No packages, credentials or server setup are required.

From the directory containing the project, use the following commands. Substitute an installed destination if needed.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
destination='platform=iOS Simulator,name=iPhone 17 Pro,OS=26.2'
xcodebuild -scheme FieldVisitTracker -destination "$destination" build
xcodebuild -scheme FieldVisitTracker -destination "$destination" -parallel-testing-enabled NO test
```

## Try the workflow

1. Tap **+**, enter a shop name, choose an outcome and optionally enter notes. Save becomes available once the required fields are valid.
2. Save while offline on a device with both Wi-Fi and cellular data disabled. Confirm the offline banner, pending badge and unsynced count.
3. Close and reopen the app offline. The saved visit should still appear on the same calendar day.
4. Reconnect. Pending and failed visits should sync automatically. Pull down on the list to request another pass or tap **Retry** on a row.

The simulator normally shares the Mac’s network. For a predictable upload failure with connectivity available, set `VISIT_MOCK_MODE` under **Product → Scheme → Edit Scheme → Run → Arguments → Environment Variables** and relaunch.

| Value | Behavior |
| --- | --- |
| `success` (default) | Succeeds after one second |
| `failFirst` | Fails when the persisted failure count is zero. Tap Retry to succeed. |
| `failure` | Fails every upload until the mode changes |

## Architecture

- **Views** render the daily summary, rows, form, loading and error states using native SwiftUI controls and adaptive colors.
- **ViewModels** validate input, coordinate saves and refresh the list. VisitsViewModel listens for network transitions with NWPathMonitor.
- **VisitStore** owns the Core Data container and main-queue context. SQLite holds the visit and its sync state together. A failed save rolls back context changes.
- **SyncService** accepts a VisitAPI implementation. Only value snapshots cross the asynchronous upload boundary. The main actor serializes status checks and claims each visit before awaiting the API.

## Persistence and retry

Each visit gets a UUID and is committed as Pending before upload. The summary counts every visit except Synced as unsynced. Today uses the local calendar, newest first. Older visits stay in SQLite and remain eligible for automatic retry.

An upload moves through Syncing to Synced or Failed. Failures retain the original data, increment the failure count and record the error. On launch, interrupted Syncing records return to Pending. An available connection at launch or a transition back online triggers one pass through outstanding visits. There is no repeating timer. Synced and in-flight visits are skipped.

## Tests

The 10 XCTest cases cover form validation, date boundaries, filters, photo compression, persistence, migration, restart recovery, failure and retry, duplicate prevention and reconnect handling. The connectivity test injects offline and online events into the same handler used by NWPathMonitor.

I verified the build and test suite on an iPhone 17 Pro simulator running iOS 26.2 with Xcode 26.2. Physical camera capture and real network transitions still need an on-device check.

## Limitations and next steps

The mock simulates latency and outcomes locally. It sends no HTTP requests and stores no remote copy. Network path availability cannot guarantee server reachability. Sync runs while the app is active and the store uses the main context for this small dataset.

My first production change would be to make the server treat the visit UUID as an idempotency key. If the server accepts an upload but the connection drops before the response arrives, retrying with that UUID should return the existing visit. This protects against duplicates across restarts. I would also add authenticated transport and bounded background retries.

## Optional shop photo

Choose one image from Photos or use Camera on a supported device. Replace or remove it before saving. Tap the thumbnail in Today’s Visits to view the attached image. The system picker grants access only to the selected item. For offline use, choose a photo already on the device.

The app renders a JPEG up to 1280 pixels on its longest edge and saves it with the visit in Core Data. The mock receives the image bytes locally. No photo is sent to a server. Existing stores migrate to the new model with empty photo fields.

## Browse visits and check sync

Use the arrows or tap the date for a calendar. Future days are disabled. Today returns to the current day. New visits always use the current time and return the list to today.

Tap Total, Synced or Unsynced to filter the selected day. Tap a shop name for the photo, outcome, notes and sync details. Failed attempts are counted across retries. A dash means no timestamp was recorded, including for visits synced before this update. Retry is available for pending and failed visits when online.
