#!/usr/bin/env python3
"""Adds the Georgian letters of Noto Sans Georgian to Rethink Sans, which has none.

Without them iOS falls back to Helvetica, whose Georgian has no medium or semibold: titles look bloated and
labels too thin. In one file the letters follow the weight axis and Dynamic Type like all the others.

Both typefaces are under the SIL Open Font License (Resources/Fonts/OFL.txt) and come from github.com/google/fonts:
ofl/rethinksans/RethinkSans[wght].ttf and ofl/notosansgeorgian/NotoSansGeorgian[wdth,wght].ttf

Usage: python3 Scripts/generate_font.py <RethinkSans.ttf> <NotoSansGeorgian.ttf>     (needs `pip install fonttools`)
"""
import sys
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.ttLib.scaleUpem import scale_upem
from fontTools.varLib import instancer

OUTPUT = Path(__file__).parent.parent / (
    "Packages/WakeDashDesignSystem/Sources/WakeDashDesignSystem/Resources/Fonts/RethinkSans.ttf"
)
# Mkhedruli, its capitals (Mtavruli), and the lari sign.
LETTERS = [*range(0x10D0, 0x1100), *range(0x1C90, 0x1CC0), 0x20BE]


def main(latin_path, georgian_path):
    latin, georgian = TTFont(latin_path), TTFont(georgian_path)
    axis = next(a for a in latin["fvar"].axes if a.axisTag == "wght")
    georgian = instancer.instantiateVariableFont(
        georgian, {"wdth": 100, "wght": (axis.minValue, axis.defaultValue, axis.maxValue)}
    )
    # Equally high small letters look equally large. Scaling the units is the easiest way to scale the variations too.
    scale = latin["OS/2"].sxHeight / georgian["OS/2"].sxHeight
    scale_upem(georgian, round(georgian["head"].unitsPerEm * scale))

    source, known = georgian.getBestCmap(), latin.getBestCmap()
    order = list(latin.getGlyphOrder())
    # Tables are read when they are first needed, and these have to be before the number of glyphs changes.
    glyphs, widths, variations = latin["glyf"].glyphs, latin["hmtx"], latin["gvar"].variations
    dict(variations)
    for code in LETTERS:
        if code in known or code not in source:
            continue
        name = source[code]
        glyph = georgian["glyf"][name]
        assert not glyph.isComposite(), f"{name} is made of other glyphs"
        glyph.removeHinting()
        if name not in order:
            order.append(name)
            glyphs[name] = glyph
            widths[name] = georgian["hmtx"][name]
            variations[name] = georgian["gvar"].variations.get(name, [])
        for table in latin["cmap"].tables:
            if table.isUnicode():
                table.cmap[code] = name
    latin.setGlyphOrder(order)
    latin["glyf"].glyphOrder = order
    # Would have to be rebuilt for the new letters. Without it the widths come from `gvar`, with the same result.
    del latin["HVAR"]
    latin.save(OUTPUT)
    print(f"{OUTPUT.name}: {len(order)} glyphs, {OUTPUT.stat().st_size // 1024} KB")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(*sys.argv[1:])
