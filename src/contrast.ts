/**
 * OKLCH to a WCAG contrast ratio, so the stylesheet can be held to the ratios its header promises.
 *
 * The colours in `src/styles/docs.css` are written in OKLCH, where lightness is set per role and dark mode is a
 * remap rather than an inversion. That is good to author in and tells you nothing about whether text is readable,
 * which is a question about sRGB luminance. This turns one into the other.
 */

/** A colour as linear sRGB, each part from 0 to 1. */
export type Rgb = { r: number; g: number; b: number }

/**
 * An OKLCH colour as linear sRGB, clamped into gamut.
 *
 * Clamping is not a detail to tidy away later: the site's own cobalt is outside sRGB at the chroma it asks for, and
 * a browser clips it to the edge of the gamut. The clipped colour is the one a reader sees, so it is the one whose
 * contrast matters.
 */
export function oklch(l: number, c: number, h: number): Rgb {
  const radians = (h * Math.PI) / 180
  const a = c * Math.cos(radians)
  const b = c * Math.sin(radians)
  const long = (l + 0.3963377774 * a + 0.2158037573 * b) ** 3
  const medium = (l - 0.1055613458 * a - 0.0638541728 * b) ** 3
  const short = (l - 0.0894841775 * a - 1.291485548 * b) ** 3
  const clamp = (v: number) => Math.min(1, Math.max(0, v))
  return {
    r: clamp(4.0767416621 * long - 3.3077115913 * medium + 0.2309699292 * short),
    g: clamp(-1.2684380046 * long + 2.6097574011 * medium - 0.3413193965 * short),
    b: clamp(-0.0041960863 * long - 0.7034186147 * medium + 1.707614701 * short),
  }
}

/** A colour's relative luminance, as WCAG 2.2 defines it. */
export function relativeLuminance({ r, g, b }: Rgb): number {
  const compand = (v: number) => (v <= 0.0031308 ? v * 12.92 : 1.055 * v ** (1 / 2.4) - 0.055)
  const linear = (v: number) => (v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4)
  const [R, G, B] = [r, g, b].map((v) => linear(compand(v))) as [number, number, number]
  return 0.2126 * R + 0.7152 * G + 0.0722 * B
}

/** The contrast between two colours, from 1 (the same) to 21 (black on white). */
export function contrast(a: Rgb, b: Rgb): number {
  const [x, y] = [relativeLuminance(a), relativeLuminance(b)]
  return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05)
}

/**
 * The OKLCH custom properties a stylesheet sets, for one of its two modes.
 *
 * Light is what `:root` sets before the dark block; dark is everything after the first mention of the dark scheme,
 * which is where the stylesheet's three dark selectors live. A property set more than once in a mode keeps the last
 * value, as the cascade would.
 *
 * `--accent: var(--td-accent, oklch(...))` reads as its fallback. That is not a convenience: off a section - the
 * home page - the fallback is exactly what renders, so it is the base palette, and reading it keeps the accent
 * pairs in the sweep instead of letting them drop out the moment the declaration gained a `var()`.
 */
export function tokens(css: string, mode: 'light' | 'dark'): Map<string, Rgb> {
  const darkFrom = css.search(/prefers-color-scheme:\s*dark/)
  const text = darkFrom < 0 ? css : mode === 'light' ? css.slice(0, darkFrom) : css.slice(darkFrom)
  const found = new Map<string, Rgb>()
  const declaration = /(--[a-z-]+):\s*(?:var\(\s*--[a-z-]+\s*,\s*)?oklch\(([\d.]+) ([\d.]+) ([\d.]+)\)/g
  for (const [, name, l, c, h] of text.matchAll(declaration)) {
    found.set(name, oklch(Number(l), Number(c), Number(h)))
  }
  return found
}

/** An `oklch(l c h)` string as linear sRGB. */
export function parseOklch(value: string): Rgb {
  const m = value.match(/oklch\(\s*([\d.]+)\s+([\d.]+)\s+([\d.]+)/)
  if (!m) throw new Error(`not an oklch colour: ${value}`)
  return oklch(Number(m[1]), Number(m[2]), Number(m[3]))
}

/**
 * `color-mix(in oklab, a <share>, b)`, which is how theme-docs tints a section's accent into its soft form.
 *
 * Mixing in oklab rather than oklch is the theme's own choice and it matters: oklch interpolates the hue angle, so
 * mixing a gold into a blue-tinted dark background swings it through green on the way.
 */
export function mixOklab(a: Rgb, b: Rgb, share: number): Rgb {
  const at = (x: number, y: number) => x * share + y * (1 - share)
  return { r: at(a.r, b.r), g: at(a.g, b.g), b: at(a.b, b.b) }
}
