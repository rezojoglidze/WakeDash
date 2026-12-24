---
name: verify
description: Verify a change to WakeDash before calling it done - tests, Release build, screenshots and the rules that are easy to break. Use after changing code, UI, assets or App Store texts.
---

1. `Scripts/test.sh <udid>`. Everything passes, with no new warnings.
2. If alarms, intents, onboarding or the challenge changed: `Scripts/test.sh <udid> --ui` on an iOS 27.0 simulator. A
   skipped test is not a pass.
3. Build the Release configuration (command in `CLAUDE.md`). `#if DEBUG` code can hide a missing import.
4. If the UI changed: `Scripts/screenshots.sh <udid> <dir>`, then look at the images. Repeat with
   `accessibility-large`, on the smallest iPhone, and in Georgian (`<dir> large ka`).
5. If any text changed: `Scripts/strings.py --check`.
6. If App Store texts changed: `Scripts/check-metadata.sh`.
7. Check that no feature imports another feature or `WakeDashServices`, and that every new failure is shown or logged.
8. List what only a real iPhone can confirm (`Docs/QA-Checklist.md`). Never report it as tested.
