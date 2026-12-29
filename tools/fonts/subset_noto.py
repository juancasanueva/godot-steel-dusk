"""Cuts Noto Sans down to the Chinese, Japanese and Korean characters the game shows.

Run it again whenever one of these texts changes in translations/words.csv:

    python tools/fonts/subset_noto.py <folder with NotoSansSC.ttf, NotoSansJP.ttf and NotoSansKR.ttf>

The variable fonts are at https://github.com/google/fonts/tree/main/ofl (notosanssc, notosansjp, notosanskr).
Needs fonttools.
"""

import csv
import sys
from pathlib import Path

from fontTools.subset import Options, Subsetter
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = Path(__file__).resolve().parents[2]
WEIGHT = 600
FONTS = {"zh": ("NotoSansSC", "中文"), "ja": ("NotoSansJP", "日本語"), "ko": ("NotoSansKR", "한국어")}  # with the name of the language


def _take_line_height(font: TTFont) -> None:
    """Lines are as high as the highest font in them, so without this every language would need more room."""
    main_font = TTFont(ROOT / "assets/fonts/BarlowSemiCondensed-SemiBold.ttf")
    scale = font["head"].unitsPerEm / main_font["head"].unitsPerEm
    for table, names in {"hhea": ["ascent", "descent", "lineGap"], "OS/2": ["sTypoAscender", "sTypoDescender", "sTypoLineGap", "usWinAscent", "usWinDescent"]}.items():
        for name in names:
            setattr(font[table], name, round(getattr(main_font[table], name) * scale))


def main(folder: Path) -> None:
    with open(ROOT / "translations/words.csv", newline="", encoding="utf-8") as table:
        rows = list(csv.DictReader(table))
    for language, (name, own_name) in FONTS.items():
        wanted = {ord(c) for c in own_name + "".join(row[language] for row in rows) if ord(c) > 0x7F}
        font = TTFont(folder / f"{name}.ttf", recalcTimestamp=False)
        missing = wanted - set(font.getBestCmap())
        if missing:
            sys.exit(f"{name} lacks {''.join(map(chr, sorted(missing)))}")
        options = Options()
        options.layout_features = []
        options.notdef_outline = True
        cutter = Subsetter(options)
        cutter.populate(unicodes=wanted)
        cutter.subset(font)
        font = instantiateVariableFont(font, {"wght": WEIGHT})
        _take_line_height(font)
        target = ROOT / f"assets/fonts/{name}.ttf"
        font.save(target)
        print(f"{target.name}: {len(wanted)} characters, {target.stat().st_size // 1024} kB")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
