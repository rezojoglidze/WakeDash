# How it works

## An alarm you can't snooze

1. A user's alarm is an AlarmKit alarm. iOS keeps and rings it, through Silent mode and Focus, whether or not
   WakeDash is running.
2. **Stop** and **Pull it back** run App Intents (`StopGuardIntent`, `OpenChallengeIntent`). Both call
   `WakeEngine.handleDismissal`, which opens an episode (`WakeSession`) and schedules the next three *re-rings*,
   2 minutes apart, or 1 in a strong current (`toughLove`).
3. Progress and activity on the mission push the re-rings back. Finishing it cancels them.
4. After 10 dismissals without finishing (20 in a strong current) it gives up. The mission still shows the next time the app
   opens, for up to 12 hours, with the progress already made.
5. If the alarm has a wake-up check, it follows after the chosen number of minutes.

`WakeStateMachine` holds these rules as pure functions.

## Backups: when iOS doesn't tell us

Developers report two things Apple doesn't document: swiping the alert away on an unlocked iPhone may stop the alarm
**without running the Stop intent**, and a custom sound may play **only once**. Either way no code of ours runs.

So every alarm is handed to iOS with up to five backup rings after it (`BackupPlanner`). Answering the alarm takes today's
backups back; they return with the next refresh after their time has passed. If the app is opened within 30 minutes of a
ring nobody answered, the mission starts too. Tones last 27 to 29.5 seconds, just under the 30-second limit.

iOS limits how many alarms an app may have without saying how many. Alarms are always scheduled before backups, and the
backups share a budget of 30.

## Skipping a morning

AlarmKit's weekly schedules can't leave out one date. `PausePlanner` therefore splits a paused alarm: weekdays the pause
doesn't touch stay weekly, and each of the others becomes a few single alarms on the dates after it (*stand-ins*, up to ten).
The alarm comes back by itself, even if WakeDash is never opened. The first refresh after the pause goes back to one weekly
alarm. The IDs of stand-ins are in the `AlarmLedger`, and a stand-in that rings counts as the alarm itself.

## Wake-up check

iOS can't react to a notification nobody answers. The follow-up alarm is therefore scheduled as soon as the mission is
done, two minutes after the notification that asks "Still up?". Confirming cancels it. Without permission for
notifications, the alarm itself is the check. It asks a single math question and never leads to another check.

## Missions

| Mission | Easy | Medium | Hard |
|---|---|---|---|
| Stack (`math`) | + and −, all numbers within 0–30 | times tables, three-term sums | multiply, then add or subtract |
| Pearls (`memory`) | 3 of 9 shells | 5 of 16 shells | 5 of 16 shells, in order |
| Dive (`barcode`) | the registered code, or any barcode or QR code | | |

Every answer of a sum fits on a pile of 20 stones; a test holds the generator to it. Keys are the alternative, and the
choice is remembered.

Pearls and Dive can always be exchanged for sums ("Having trouble?"), and a missing camera offers it directly.
**Stop in an emergency** ends any alarm after a 10-second countdown. It is recorded, but isn't a wake-up.

## Rules the engine keeps

- **One operation at a time.** Intents, the mission and the list change the same alarms. `WakeEngine.serialized` queues
  everything that awaits the system. Code inside a serialized block must not call another serialized method: it would
  wait for itself.
- **Never lose the safety net.** IDs are saved before scheduling, new rings are scheduled before old ones are cancelled,
  and the first re-ring is retried.
- **Unfinished demands add up.** A second alarm merges into the unfinished mission; it never makes it easier.
- **Unknown isn't empty.** If the system can't list its alarms, nothing is switched off. If the database can't be read,
  no unknown alarm is cancelled.
- **Never read AlarmKit's authorization synchronously while running.** `authorizationState` deadlocks with the alarm
  daemon if the permission has just changed, and freezes the app. `AlarmAuthorization` reads it once at launch.
- **Say when it won't ring.** Alarms the system refused are marked "Won't ring" and don't count as the next alarm.

## Reconciliation

`WakeEngine.refresh()` runs on launch, on becoming active, and when alarms, the permission, the clock or the time zone
change. `AlarmLedger` remembers what iOS was given for each alarm. Refresh reschedules what is missing or outdated, switches
off one-time alarms that have rung, cancels alarms nothing refers to, and starts the mission if an alarm is ringing or was
missed. It never silences a ringing alert: the alarm volume may be up while the media volume is at zero.

## What iOS doesn't allow

- An app can't open itself, stop the user from silencing an alert, or set the alarm volume.
- In the background the app's own tone stops. The re-rings take over.
- A locked iPhone has to be unlocked before the mission can be shown.
- Nothing rings while the iPhone is off, or after alarms were disallowed in Settings.

## Widgets and the Live Activity

`WakeDashWidgets` can't ask the engine. The engine publishes a `WidgetBoard` with the next twelve rings through the App
Group, and the widget moves on by itself. **Skip once** is a `LiveActivityIntent`, so it runs in the app, where the engine is.

While an episode is open, `GlanceService` shows a Live Activity with the time until the next ring. The Stop button's intent
may start it in the background, because it is a `LiveActivityIntent` too. All of this comes after the scheduling, and its
failures are only logged: it must never get in the way of an alarm.

## The challenge window

`ChallengeWindow` shows the challenge in its own `UIWindow`. A `fullScreenCover` can't be presented while a sheet or
dialog is open, and an alarm must not depend on that.

## Language

English or Georgian, chosen in Settings or following the iPhone. The choice is kept where iOS keeps the language of one app
(`AppleLanguages`), so the Settings app and WakeDash agree. iOS fixes `Locale.current` at launch, so for the change to show at
once the views are given the locale, and everything else asks `Locale.app`.

iOS stores the texts of an alert with the alarm. The language is therefore part of the fingerprint the engine compares, and
changing it schedules every alarm and backup again. English adds nothing to it, so an update doesn't reschedule anyone's alarms.
The widgets run in their own process and read the language from the `WidgetBoard`.

## Storage

| What | Where |
|---|---|
| Alarms, wake-up history | SwiftData (`SwiftDataStore`), saved explicitly after each change |
| Unfinished episode, wake-up checks, alarm ledger | `UserDefaults` (`UserDefaultsWakeStateStore`) |
| Preferences | `UserDefaults` (`Preferences`) |
| The next rings, for the widgets | `UserDefaults` of the App Group (`WidgetBoardStore`) |
