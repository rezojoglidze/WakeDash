# WakeDash

iPhone alarm that only stays off after the user finishes a mission: sums (Stack), memory (Pearls) or a barcode (Dive). The character is
Pebble, a sea otter. Swift 6, SwiftUI, Observation, AlarmKit, SwiftData.
iOS 26.1+, iPhone only. Never add a macOS, Catalyst, iPad or visionOS destination.

## Git rules (mandatory)

- Never commit or push without the user's explicit approval for that specific commit or push.
- Commit as **Rezo Joglidze <rezojoglidze7@gmail.com>**, set with `git config --local`. Never change global Git settings.
- Never use Claude or Anthropic as author or committer, and never add `Co-Authored-By` or any AI attribution to commits or PRs.

## Commands

```sh
xcrun simctl list devices available                   # pick a simulator
Scripts/test.sh <udid>                                # unit tests
Scripts/test.sh <udid> --ui                           # end-to-end; use an iOS 27.0 simulator
Scripts/screenshots.sh <udid> <dir> [content-size] [en|ka]  # every screen; erases the app's data on that simulator
Scripts/strings.py                                    # add new strings to the catalog; fails if one isn't translated
xcodebuild -project WakeDash.xcodeproj -scheme WakeDash -configuration Release \
  -destination 'generic/platform=iOS' build CODE_SIGNING_ALLOWED=NO
```

- Use `xcrun swift`, not the `swift` on `PATH` (an older toolchain). Packages are iOS-only, so `swift test` doesn't work.
- Keep DerivedData outside `~/Desktop`.
- The iOS 27.2 and 27.3 simulators deny AlarmKit without a prompt. That's the simulator, not the app.

## Sound while testing

**Simulators must stay silent.** The owner doesn't want to hear alarms during testing. A Debug build in a simulator rings
with `silence.wav`; never launch it with `-sound` unless the user asks to hear it. A Release build or an older install
has real sounds, so don't run those in a simulator and leave their alarms scheduled: uninstall the app afterwards.

## Architecture

```
WakeDashCore           models, service protocols, WakeStateMachine, WakeEngine, Preferences, AppRouter
  └ WakeDashTestSupport  mocks of every protocol, TestEnvironment (test targets only)
WakeDashDesignSystem   tokens, Pebble (PebbleArt), SeaScene, components
WakeDashServices       AlarmKit / UserNotifications / AVFoundation / camera / SwiftData / widgets → Core
*Feature               Alarms, Challenge, Insights, Settings, Onboarding               → Core, DesignSystem
WakeDashApp (Xcode)    AppEnvironment (composition root), App Intents, ChallengeWindow → everything
WakeDashWidgets (Xcode) widgets, Live Activity; WakeDashShared holds what both targets need → Core, DesignSystem
```

- Features never import each other or `WakeDashServices`. Only `AppEnvironment` creates live services.
- `WakeEngine` is the single source of alarm state. Read `Docs/How-It-Works.md` before changing it, above all the
  rules on serialized operations, re-rings and backups. A bug there makes someone oversleep.
- MVVM: views hold no logic; view models are `@MainActor @Observable final class` and take dependencies in `init`.

## Must stay as they are once released

- `WakeAlarm` / `WakeEvent` and their properties (SwiftData schema), `UserDefaults` keys, `WakeContext` coding keys,
  `AlarmSound` and `Mission` raw values. New stored properties need a default; extend `MigrationTests`.
- Intent type and parameter names: alarms that are already scheduled refer to them.
- `WidgetBoard`, `Drift` and the App Group: widgets and activities of the old version read what the new one writes.
- `AppLanguage` raw values, and `AppleLanguages` as the place the choice is kept: iOS reads it too.
- App Intents, the sounds and `AccentColor` live in the app target: the system only looks for them there.

## Conventions

- No force unwraps, `try!`, singletons or silent `try?` where the user would lose something. Errors reach
  `WakeEngine.issue`, `unscheduled` or the log.
- Colors, spacing, type and motion come from the design system. Read `Docs/Design-Context.md` before changing UI.
- Tests use `TestEnvironment` and its clock, never real time. Every fixed bug gets a test.
- Doc comments explain why, not what.

## Localization (English and Georgian)

- One catalog for all targets and packages: `WakeDashShared/Localizable.xcstrings`. Permission texts are in
  `WakeDashApp/Resources/InfoPlist.xcstrings`.
- Every new user-facing string gets a Georgian translation in the same change. Run `Scripts/strings.py`.
- In a view, a SwiftUI `Text("…")` or `LocalizedStringKey` is enough. Anywhere else use `String(app:)`, never
  `String(localized:)`: that keeps the language of the launch.
- Format dates, numbers and lists with `.locale(.app)`, times with `ClockTime.formatted`, weekday names with
  `Calendar.app`.
- A number and its noun are one string with plural forms in the catalog. Georgian keeps the noun singular.
- Text iOS keeps (alerts, notification buttons, widgets) has to be rewritten when the language changes.
- Georgian is longer than English. Look at new screens in both languages.

## Before finishing

Run the `verify` skill.
