# StudyKit

Study Copilot's data and rules for native apps: iOS 18 and macOS 15, Swift 6, no third-party packages, no interface code. Copy the folder; it needs nothing else from this repo.

## Start

```swift
let config = StudyConfig(callbackScheme: "studycopilot", keychainService: "com.example.app", storageDirectory: folder)
let auth = AuthClient(config: config)
let store = StudyStore(remote: LiveRemote(auth: auth), storageDirectory: folder)   // folder nil: memory only
let demo  = StudyStore(remote: DemoRemote(), storageDirectory: nil)                // no network, Keychain or files

try await auth.signIn { url, scheme in /* ASWebAuthenticationSession; return the callback URL */ }
await store.refresh()
store.rows(Todo.self)            // never waits for the network
store.setTodoDone(id, true)      // shows at once, queued, sent, and pushed to Microsoft To Do
```

- **Sign-in** opens Google in the browser and listens on `localhost:3000` for one reply, because that is the only local address on the project's allowed list. If the port is taken it throws `StudyError.portInUse`. Call `auth.resumeSignIn()` when the app returns to the front. The session is kept in the Keychain on this device only; on a Mac without the entitlement it uses the login keychain. Sign out with `auth.signOut()` and then `store.erase()`.
- **The site's API routes** get the session as the cookie the website expects, minus the refresh token, so the site can never use it up. An expired Google or Microsoft connection arrives as `StudyError.reconnectNeeded`; it can only be fixed on the website.
- **State to show:** `store.sync`, `lastSynced`, `pending` (waiting to be sent), `refused` (undone, with `error`; offer `retry` or `discard`), `mirrorWarning` (Microsoft To Do refused a change: offer `retryTodoMirror()` or `letTodoWin()`; pulls wait until then, also after a restart) and `storageProblem` (the phone couldn't save the queue).
- **After every sign-in and launch** call `store.adopt(owner: session.userID)` before showing or syncing anything. If the data belongs to another account it is erased, so it can never be shown to or sent as someone else.
- **Undo a delete** with `store.restore(store.delete(…))`, or `restoreTodo(store.deleteTodo(id))` for todos. Rows that went with it and links that were cleared come back too.
- **Raw ids** are untouched: `BbAssignment.bbId` ("column:_123_1"), timetable UIDs, `gcal:<id>`, and database ids.

## What works offline

| | Calls |
| --- | --- |
| **Reads: always, from the cache** | `rows`, `row`, `reply`, `calendarEvents` (nil if that range was never fetched, which isn't the same as empty), `openTimer` (last known), `LocalSearch.run`, everything in `Logic/` |
| **Writes: show at once, queued, sent in order** | Todos, lists, habits, steps, lecture prep, readings, session tasks, Blackboard marks, coursework, captured study tasks, workspaces, folders, sources, log, manual time, people, conversations, follow-ups, Bible answers, notes and progress, prompts, links, apps, settings; also plain `insert`, `update`, `delete` |
| **Queued, then sent through the site** | Microsoft To Do copies of todo changes, Google Contacts copies of edits |
| **Needs a connection to the database** | `startTimer`, `pauseTimer`, `resumeTimer`, `stopTimer`, `switchTimer`, `discardTimer`, `timeTotals` (the server keeps the time), `passage`, `importBibleStudy` |
| **Needs the live site** | `searchSite`, `extractDrafts`, `extractPerson`, `createEvent`, `refreshCalendar`, `refreshTimetable`, `scheduleRoutine`, `removeRoutineInstance`, `confirmTimeBlock`, `pullTodos`, `refreshBalances`, `syncStarling`, `syncGoogleContacts`, `importInstagram`, `parseStatement`, `commitStatement`, `oneNotePages` |

`extractDrafts` and `extractPerson` only return drafts. Nothing is saved until you call a write with what the user confirmed.

## Known differences on the live database

- `follow_ups` has `done`; the website's code writes `completed_at`, which isn't there. Use `setFollowUpDone` and `PeopleLogic.isDone`.
- Microsoft To Do pushes need migration `20261009010000`, live since 25 December 2026. `pullTodos` returns "held" while a push is failing, because a pull would undo the change.
- `notes_documents` isn't there, so it has no model.

Tests: `swift test --package-path ios/StudyKit`. Before a build goes to anyone, also run them optimised, as the App Store build is: `swift test --package-path ios/StudyKit -c release -Xswiftc -enable-testing --scratch-path ios/StudyKit/.build/optimised`. On 25 December 2026 a compiler fault emptied every table and crashed the app there, while the ordinary run passed.
