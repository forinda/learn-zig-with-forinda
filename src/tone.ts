import { partFor } from '~/light.ts'

/** The red, green and blue light of a colour by lightness, strength and hue in degrees (as in gfx's hue.zig). A screen can
 * show it if they're all from 0 to 1. */
function lights(lightness: number, strength: number, hue: number) {
  const [a, b] = [strength * Math.cos((hue * Math.PI) / 180), strength * Math.sin((hue * Math.PI) / 180)]
  const l = (lightness + 0.3963377774 * a + 0.2158037573 * b) ** 3
  const m = (lightness - 0.1055613458 * a - 0.0638541728 * b) ** 3
  const s = (lightness - 0.0894841775 * a - 1.291485548 * b) ** 3
  return [
    4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
    -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
    -0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s,
  ]
}

export const fits = (lightness: number, strength: number, hue: number) =>
  lights(lightness, strength, hue).every((light) => light >= -0.0005 && light <= 1.0005)

/** The strongest strength up to this one that a screen can show. */
export function shown(lightness: number, strength: number, hue: number) {
  if (fits(lightness, strength, hue)) return strength
  let [low, high] = [0, strength]
  for (let i = 0; i < 16; i++) {
    const half = (low + high) / 2
    if (fits(lightness, half, hue)) low = half
    else high = half
  }
  return low
}

/** The colour as #rrggbb, weaker if it doesn't fit. */
export const toHex = (lightness: number, strength: number, hue: number) =>
  '#' +
  lights(lightness, shown(lightness, strength, hue), hue)
    .map((light) =>
      Math.round(partFor(Math.min(1, Math.max(0, light))) * 255)
        .toString(16)
        .padStart(2, '0'),
    )
    .join('')
