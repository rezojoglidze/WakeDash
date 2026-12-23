#!/usr/bin/env python3
"""Generates the asset-catalog color sets (light + dark variants).

Usage: python3 Scripts/generate_assets.py
"""
import json
import os

REPO = os.path.join(os.path.dirname(__file__), "..")
APP = os.path.join(REPO, "WakeDashApp", "Resources", "Assets.xcassets")
DESIGN_SYSTEM = os.path.join(
    REPO, "Packages", "WakeDashDesignSystem", "Sources", "WakeDashDesignSystem", "Resources", "Colors.xcassets"
)

# name: (light hex, dark hex)
COLORS = {
    "AccentColor": ("C93A0E", "FF7A47"),       # first light
    "LaunchBackground": ("0B1122", "0B1122"),  # ink: the launch screen and the sky before dawn
    "OnAccent": ("FFFFFF", "0B1122"),          # text/icon on top of the accent
    "Canvas": ("F6F4F0", "080C18"),            # screen background
    "Card": ("FFFFFF", "141B30"),
    "Success": ("1B7F46", "63D69A"),
    "Danger": ("B00E2F", "FF8FA0"),
}

# Read by Xcode from the app's own catalog: the global tint and the launch screen.
APP_COLORS = {"AccentColor", "LaunchBackground"}


def component(hex_value):
    r, g, b = (int(hex_value[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return {"color-space": "srgb", "components": {"red": f"{r:.3f}", "green": f"{g:.3f}", "blue": f"{b:.3f}", "alpha": "1.000"}}


def write_json(path, payload):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        json.dump(payload, f, indent=2)
        f.write("\n")


for root in (APP, DESIGN_SYSTEM):
    write_json(os.path.join(root, "Contents.json"), {"info": {"author": "xcode", "version": 1}})

for name, (light, dark) in COLORS.items():
    root = APP if name in APP_COLORS else DESIGN_SYSTEM
    write_json(
        os.path.join(root, f"{name}.colorset", "Contents.json"),
        {
            "colors": [
                {"idiom": "universal", "color": component(light)},
                {
                    "idiom": "universal",
                    "appearances": [{"appearance": "luminosity", "value": "dark"}],
                    "color": component(dark),
                },
            ],
            "info": {"author": "xcode", "version": 1},
        },
    )

write_json(
    os.path.join(APP, "AppIcon.appiconset", "Contents.json"),
    {
        "images": [
            {"filename": "icon-light.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
            {
                "appearances": [{"appearance": "luminosity", "value": "dark"}],
                "filename": "icon-dark.png",
                "idiom": "universal",
                "platform": "ios",
                "size": "1024x1024",
            },
            {
                "appearances": [{"appearance": "luminosity", "value": "tinted"}],
                "filename": "icon-tinted.png",
                "idiom": "universal",
                "platform": "ios",
                "size": "1024x1024",
            },
        ],
        "info": {"author": "xcode", "version": 1},
    },
)
write_json(
    os.path.join(APP, "LaunchMark.imageset", "Contents.json"),
    {
        "images": [
            {"filename": f"launch-mark@{scale}x.png", "idiom": "universal", "scale": f"{scale}x"} for scale in (2, 3)
        ],
        "info": {"author": "xcode", "version": 1},
    },
)
print("assets written")
