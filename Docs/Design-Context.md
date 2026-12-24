# WakeDash design

**Don't snooze. Dash.**

## The idea

The dash is the horizon. Progress runs along it and the sun rises behind it: in the first launch, in the challenge, and
on the next-alarm card. The mark is the same picture, a sun rising behind a dash with a shorter dash trailing it.

- **Progress is always the dash.** Don't add progress bars, rings or dots.
- **The sun means awake.** Use it for solved, woken up and streaks, never as decoration.
- **From dusk to morning.** A mission starts at dusk, easy on eyes that have just opened, and finishing it turns the whole
  screen into morning. The first launch does the same after one answer. Elsewhere the scene follows light and dark mode.
- **Motion explains, then rests.** Nothing loops. With Reduce Motion, movement becomes a short change.

## Tokens (`WakeDashDesignSystem`)

| Token | Light | Dark | Use |
|---|---|---|---|
| `accent` | `#A84823` terracotta | `#F0A36B` peach | Actions and selection |
| `onAccent` | `#FFFFFF` | `#2A1A12` | Text on the accent |
| `canvas` | `#FBF4EA` paper | `#1A1412` cocoa | Screen background |
| `card` | `#FFFCF7` | `#261D1A` | Surfaces |
| `raised` | `#F3E8DA` | `#342824` | Fills on a card |
| `text` / `textSecondary` | `#2F231D` / `#6E5B50` | `#F8EEE4` / `#C4B2A5` | |
| `success` / `danger` | `#4A6A3A` / `#A8322A` | `#A7C08F` / `#F0938A` | Always with an icon and words |

Warm neutrals, one accent, no neon, no pure black or white surfaces. Text pairs meet WCAG AA (4.5:1). Colors are generated
by `Scripts/generate_assets.py`; the sky is in `Palette.Sky`. Lists and forms keep the system's text colors, because
overriding them also recolors steppers and footers.

**Type.** SF Pro at its natural width (`Typography`). Size sets the hierarchy, not weight: headlines are semibold, large times
and equations regular. Don't use expanded, heavy or black styles; they look bloated. Everything follows Dynamic Type.

**Mark.** `BrandMark` and `Scripts/generate_icon.swift` share one geometry; change them together. Light icon: dawn. Dark
icon: night. Tinted: grayscale.

## Screens

- **Launch.** The mark on the canvas color. `LaunchReveal` starts from the same frame and dashes off in half a second,
  without blocking touches.
- **First launch.** One answer turns night into morning; pick a time; done. The alarm permission is asked for only when the
  user taps "Wake me at …". Skipping is always possible.
- **Alarms.** A waiting wake-up check, the next alarm, the list. A missing permission is explained at the top.
- **Editor.** A sheet with **Preview this alarm** always in reach. It can't be swiped away with unsaved changes.
- **Preview.** The alarm from ring to finish, as it is set up in the editor, with its sound. Nothing is saved.
- **Mission.** The question in the sky, keys, tiles or camera on the ground, within reach of a thumb. Targets are at least
  58 pt high.
- **Good morning.** The sun is out and today's sun joins the week.
- **Insights.** One sentence that says something, then the numbers behind it.

## Voice

Short, dry, on your side. "You're up." "Won't ring." No exclamation marks except when greeting someone who just woke up.
