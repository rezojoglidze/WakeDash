<p align="center"><img src="WakeDashApp/Resources/Assets.xcassets/AppIcon.appiconset/icon-light.png" width="120" alt="WakeDash icon: a sea otter looking out of the water"></p>

<h1 align="center">WakeDash</h1>
<p align="center"><strong>Otters hold on so they do not drift apart.</strong><br>An iPhone alarm that keeps coming back until you pull Pebble back: with stones, pearls or a barcode.</p>

<p align="center">
  <img src="Docs/Screenshots/first-launch.png" width="180" alt="First launch"> <img src="Docs/Screenshots/mission.png" width="180" alt="Stacking stones to solve a sum"> <img src="Docs/Screenshots/alarms.png" width="180" alt="The next alarm above the sea"> <img src="Docs/Screenshots/raft.png" width="180" alt="The raft">
</p>

iPhone only · iOS 26.1+ · Swift 6 · SwiftUI · AlarmKit · SwiftData · English and Georgian · no third-party code (one bundled typeface, Rethink Sans)

## Getting started

Open `WakeDash.xcodeproj` in Xcode 27, choose your team under *Signing & Capabilities*, and run. Alarms are best tested
on an iPhone. Of the simulators, iOS 27.0 shows the AlarmKit prompt; 27.2 and 27.3 deny it without asking.

```sh
Scripts/test.sh <simulator-udid>              # unit tests
Scripts/test.sh <simulator-udid> --ui         # end-to-end, including a real alarm
Scripts/screenshots.sh <simulator-udid> <dir> # every screen, light and dark
Scripts/strings.py                            # adds new strings to the catalog, checks the translations
Scripts/check-metadata.sh                     # App Store text limits
```

## Structure

| Package | Responsibility |
|---|---|
| `WakeDashCore` | Models, service protocols, the wake-up state machine and `WakeEngine`. No UI. |
| `WakeDashServices` | AlarmKit, notifications, sound, SwiftData and `UserDefaults` |
| `WakeDashDesignSystem` | Tokens, Pebble, the living sea and shared components |
| `AlarmsFeature` · `ChallengeFeature` · `InsightsFeature` · `SettingsFeature` · `OnboardingFeature` | One screen area each: views and view models |
| `WakeDashApp` | The app target: composition root, App Intents, challenge window, bundled resources |
| `WakeDashWidgets` · `WakeDashShared` | Widgets and the Live Activity · the intent both targets need |

## Documentation

[How it works](Docs/How-It-Works.md) · [Design](Docs/Design-Context.md) · [Manual checks](Docs/QA-Checklist.md) ·
[App Store](Docs/App-Store.md) · [Privacy policy](Docs/Privacy-Policy.md)

`Scripts/generate_sounds.py`, `generate_assets.py` and `generate_icon.sh` regenerate the tones, colors, icon and launch image.
`generate_font.py` adds the Georgian letters to Rethink Sans.

Alarms are silent in a simulator (Debug builds), so testing doesn't ring through your speakers. Launch with `-sound` to hear them.

The app and its widgets share an App Group (`group.com.joglika.wakedash`). With automatic signing Xcode registers it, and the
widgets' App ID, for your team on the first build for an iPhone.
