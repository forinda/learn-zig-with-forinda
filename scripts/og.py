#!/usr/bin/env python3
"""Write the social card's HTML, ready to screenshot at 1200x630 into public/og.png.

    npx vite build                                   # so the fonts are in dist/client/assets
    python3 scripts/og.py                            # writes dist/client/_og.html
    (cd dist/client && python3 -m http.server 5197)  # then screenshot /_og.html at 1200x630

Regenerate it whenever the name, the headline or the mark changes: the old card said
"Zero to Hero in Zig" for a while after the site stopped being called that, and every
link shared anywhere showed it.
"""
import glob
import os
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
DIST = ROOT / "dist" / "client"

TITLE = "Master software engineering"
LEDE = ("Free education on the hard parts of computing: a database, a kernel, a compiler "
        "and a language model, each built from scratch in Zig and checked with numbers.")
NAME = "Tutme"


def font(pattern: str) -> str:
    hits = glob.glob(str(DIST / "assets" / pattern))
    if not hits:
        raise SystemExit(f"no font matching {pattern} in dist/client/assets — run npx vite build first")
    return "/assets/" + os.path.basename(hits[0])


def main() -> None:
    sans = font("geist-latin-wght-normal-*.woff2")
    art = (ROOT / "public" / "art" / "agama-lab.svg").read_text()
    # the card is dark, so the art's cream and outline read as drawn; only the ground shadow is wrong on dark
    art = art.replace('<ellipse cx="290" cy="288" rx="265" ry="8" fill="#000" opacity="0.1"/>', "")
    art = art.replace('stroke="#2a1d14" stroke-width="4.5" stroke-linecap="round" opacity="0.3"',
                      'stroke="#8c93a3" stroke-width="4.5" stroke-linecap="round" opacity="0.5"')
    html = f"""<!doctype html>
<html lang="en-GB"><head><meta charset="utf-8"><title>og</title>
<style>
@font-face {{ font-family: 'Geist'; src: url('{sans}') format('woff2-variations');
  font-weight: 100 900; font-display: block; }}
* {{ margin: 0; box-sizing: border-box }}
body {{ width: 1200px; height: 630px; overflow: hidden; background: oklch(0.15 0.03 266);
  color: oklch(0.97 0.005 265); font-family: 'Geist', system-ui, sans-serif;
  display: flex; flex-direction: column; position: relative }}
.top {{ display: flex; align-items: center; gap: 16px; padding: 56px 72px 0 }}
.mark {{ width: 56px; height: 56px; display: grid; place-items: center }}
.name {{ font-size: 30px; font-weight: 650; letter-spacing: -0.02em; color: oklch(0.99 0 0) }}
.name span {{ color: oklch(0.78 0.12 255) }}
.body {{ flex: 1; display: flex; align-items: center; gap: 24px; padding: 0 72px }}
h1 {{ font-size: 76px; line-height: 1.02; letter-spacing: -0.05em; font-weight: 650 }}
p {{ margin-top: 22px; font-size: 22px; line-height: 1.5; color: oklch(0.78 0.025 265); max-width: 46ch }}
.art {{ flex: 0 0 470px; margin-top: 28px }}
.art svg {{ width: 100%; height: auto }}
.art .spark {{ opacity: 1 !important; animation: none !important }}
.art .bub {{ opacity: .9 !important; animation: none !important }}
.art .pop {{ transform: none !important; animation: none !important }}
.road {{ height: 14px; background: repeating-linear-gradient(90deg,
  oklch(0.69 0.19 40) 0 46px, transparent 46px 86px) }}
</style></head>
<body>
  <div class="top">
    <div class="mark">
      <svg width="54" height="54" viewBox="0 0 64 64" aria-hidden="true">
        <rect x="2.5" y="30.5" width="59" height="27" rx="6" fill="#101624" stroke="#2f6fe0" stroke-width="2.6"/>
        <path d="M18 31C18 16.5 24.5 9 32 9C39.5 9 46 16.5 46 31Z" fill="#ff6a2b"/>
        <path d="M20.5 18.5C20.5 6.5 43.5 6.5 43.5 18.5C37 14 27 14 20.5 18.5Z" fill="#f7a41d"/>
        <circle cx="26" cy="23.5" r="5" fill="#fffaf0"/><circle cx="26.5" cy="24" r="2.3" fill="#2a1d14"/>
        <circle cx="38" cy="23.5" r="5" fill="#fffaf0"/><circle cx="38.5" cy="24" r="2.3" fill="#2a1d14"/>
        <path d="M11 39.5L16.5 44L11 48.5" fill="none" stroke="#f8fafe" stroke-width="3.6"
          stroke-linecap="round" stroke-linejoin="round"/>
        <rect x="21.5" y="45.5" width="13" height="4.6" rx="2.3" fill="#ff6a2b"/>
      </svg>
    </div>
    <p class="name">Tut<span>me</span></p>
  </div>
  <div class="body">
    <div>
      <h1>{TITLE}</h1>
      <p>{LEDE}</p>
    </div>
    <div class="art">{art}</div>
  </div>
  <div class="road"></div>
</body></html>
"""
    out = DIST / "_og.html"
    out.write_text(html)
    print(f"wrote {out} — screenshot it at 1200x630 into public/og.png")


if __name__ == "__main__":
    main()
