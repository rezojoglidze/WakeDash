# App Store

The texts are in `AppStore/metadata/en-US/`, one file per field (the layout fastlane `deliver` reads).
`Scripts/check-metadata.sh` checks every length limit and repeated keywords.

## Search strategy

| Field | Text | Why |
|---|---|---|
| Name | WakeDash: Math Alarm Clock | Brand first, then the category term and what sets the app apart |
| Subtitle | No snooze for heavy sleepers | The audience and the promise, in the words people search for |
| Keywords | see `keywords.txt` | Only words that aren't in the name or subtitle; single words, because Apple combines them |

- Don't add competitors' names (guideline 2.3.7) or "loud": iOS decides the volume.
- These choices follow how comparable apps describe themselves, not measured search volume. Check them with
  an ASO tool or Apple Ads search popularity before launch, then change one field per release.
- A web search in December 2026 found no app called WakeDash. That isn't a trademark search: do one, and
  reserve the name in App Store Connect, before spending on the brand.

## Settings

- Category: Lifestyle (as in the build settings). Consider Health & Fitness as the secondary one.
- Age rating: 4+. Price: free, no in-app purchases.
- App Privacy: **Data Not Collected**. Matches `PrivacyInfo.xcprivacy`.
- Export compliance: none. The app contains no encryption of its own and makes no network requests, which
  `ITSAppUsesNonExemptEncryption = NO` in `Info.plist` declares, so App Store Connect doesn't ask for each build.
  Revisit it if the app ever adds encryption.
- Privacy policy URL (required): publish `Docs/Privacy-Policy.md`. Support URL (required): still to be chosen.

## Screenshots

Capture on a 6.9-inch simulator with `Scripts/screenshots.sh`, in this order. The first three show in search.

| # | Screen | Caption |
|---|---|---|
| 1 | `home-light` | Pebble drifts while you sleep |
| 2 | `stack` | Pull Pebble back to stop the alarm |
| 3 | `goodmorning` | Got you. |
| 4 | `editor-light` | Set the time with the tide |
| 5 | `raft-light` | Every morning, one more holds on |

## Review notes

> WakeDash uses AlarmKit. Finish the welcome with "Hold on until …" and allow alarms, then set a one-time alarm
> for the next minute. When it rings, tap "Pull it back" and stack stones that add up to each sum. Tapping Stop makes it
> ring again after two minutes by design: that is what the app is for, and it is explained on first launch.
> The user can always end it: "Having trouble?" > "Stop in an emergency" stops any alarm after 10 seconds.
> The camera is only for the optional barcode mission (New alarm > To stop it > Dive). "Rehearse" in the
> editor shows the whole experience without waiting for an alarm.

## Before submitting

- [ ] Register `com.joglika.wakedash` and create the app record. It is a new app to iOS: it can't update, or
      read the data of, an app with another bundle identifier.
- [ ] Complete `Docs/QA-Checklist.md` on a real iPhone.
- [ ] Archive with a distribution profile and validate in Organizer.
