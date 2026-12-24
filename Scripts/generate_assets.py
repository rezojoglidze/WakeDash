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
    "AccentColor": ("A84823", "F0A36B"),       # terracotta / peach
    "LaunchBackground": ("FBF4EA", "1A1412"),  # same as Canvas
    "OnAccent": ("FFFFFF", "2A1A12"),          # text/icon on top of the accent
    "Canvas": ("FBF4EA", "1A1412"),            # screen background: warm paper / cocoa
    "Card": ("FFFCF7", "261D1A"),
    "Raised": ("F3E8DA", "342824"),            # fills on a card
    "TextPrimary": ("2F231D", "F8EEE4"),
    "TextSecondary": ("6E5B50", "C4B2A5"),
    "Success": ("4A6A3A", "A7C08F"),           # sage
    "Danger": ("A8322A", "F0938A"),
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
            image
            for scale in (2, 3)
            for image in (
                {"filename": f"launch-mark@{scale}x.png", "idiom": "universal", "scale": f"{scale}x"},
                {
                    "appearances": [{"appearance": "luminosity", "value": "dark"}],
                    "filename": f"launch-mark-dark@{scale}x.png",
                    "idiom": "universal",
                    "scale": f"{scale}x",
                },
            )
        ],
        "info": {"author": "xcode", "version": 1},
    },
)
print("assets written")
