#!/usr/bin/env python3
"""Keeps the string catalog in step with the code.

All targets and packages share one catalog, `WakeDashShared/Localizable.xcstrings`, because `Text("…")` and
`String(app: "…")` look in the main bundle. Xcode only collects the strings of a target for that target's own catalog, so
this asks the compiler which strings there are, adds new ones, and fails if one isn't translated or isn't used any more.

Usage: Scripts/strings.py            add what is missing, then report
       Scripts/strings.py --check    only report
"""
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOG = ROOT / "WakeDashShared/Localizable.xcstrings"
DERIVED = Path(os.environ.get("TMPDIR", tempfile.gettempdir())) / "wakedash-strings"
LANGUAGES = ["ka"]
PLACEHOLDER = re.compile(r"%(?:(\d+)\$)?(@|lld|arg)")


def strings_in_code():
    """Every key the compiler has seen, with the files it is used in."""
    build = subprocess.run(
        ["xcodebuild", "build", "-project", "WakeDash.xcodeproj", "-scheme", "WakeDash", "-quiet",
         "-destination", "generic/platform=iOS Simulator", "-derivedDataPath", str(DERIVED),
         "SWIFT_EMIT_LOC_STRINGS=YES", "CODE_SIGNING_ALLOWED=NO", "ONLY_ACTIVE_ARCH=YES", "ARCHS=arm64"],
        cwd=ROOT, capture_output=True, text=True,
    )
    if build.returncode:
        sys.exit(build.stdout + build.stderr)
    found = {}
    for path in DERIVED.rglob("*.stringsdata"):
        data = json.loads(path.read_text())
        source = Path(data["source"])
        if not source.exists():
            continue  # Left over from a file that was deleted or renamed.
        for entry in data["tables"].get("Localizable", []):
            found.setdefault(entry["key"], set()).add(source.name)
    return found


def texts(localization):
    """The text of a translation, or all of its plural forms."""
    if "stringUnit" in localization:
        return [localization["stringUnit"]["value"]]
    return [form["stringUnit"]["value"] for form in localization.get("variations", {}).get("plural", {}).values()]


def arguments(text):
    """Which argument is shown where, whatever the order."""
    return sorted((int(number or index + 1), kind) for index, (number, kind) in enumerate(PLACEHOLDER.findall(text)))


def main():
    catalog = json.loads(CATALOG.read_text())
    entries, used = catalog["strings"], strings_in_code()
    problems = []
    for key in sorted(used.keys() - entries.keys()):
        problems.append(f"new:          {key!r} ({', '.join(sorted(used[key]))})")
        if "--check" not in sys.argv:
            # Manual, or Xcode would mark the strings of the packages as unused.
            entries[key] = {"extractionState": "manual"}
    problems += [f"unused:       {key!r}" for key in sorted(entries.keys() - used.keys())]
    for key, entry in sorted(entries.items()):
        if not entry.get("shouldTranslate", True):
            continue
        for language in LANGUAGES:
            translated = texts(entry.get("localizations", {}).get(language, {}))
            if not all(translated) or not translated:
                problems.append(f"untranslated: {key!r} [{language}]")
            elif any(arguments(text) != arguments(key) for text in translated):
                problems.append(f"placeholders: {key!r} [{language}]")
    if "--check" not in sys.argv:
        catalog["strings"] = dict(sorted(entries.items()))
        CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2, separators=(",", " : ")) + "\n")
    print("\n".join(problems) or f"{len(entries)} strings, all translated.")
    sys.exit(bool(problems))


if __name__ == "__main__":
    main()
