// The colours of a terminal, for the figures (as in gfx's palette.zig).
import { nearestColor, type Rgb } from '~/photo.ts'

/** The usual look of the first sixteen. */
export const sixteen: Rgb[] = [
  [0, 0, 0],
  [205, 0, 0],
  [0, 205, 0],
  [205, 205, 0],
  [0, 0, 238],
  [205, 0, 205],
  [0, 205, 205],
  [229, 229, 229],
  [127, 127, 127],
  [255, 0, 0],
  [0, 255, 0],
  [255, 255, 0],
  [92, 92, 255],
  [255, 0, 255],
  [0, 255, 255],
  [255, 255, 255],
]
const steps = [0, 95, 135, 175, 215, 255] as const
/** Number 16 to 255: a cube of 6 x 6 x 6, and 24 greys. */
export const others: Rgb[] = [
  ...Array.from(
    { length: 216 },
    (_, i): Rgb => [steps[Math.floor(i / 36)]!, steps[Math.floor(i / 6) % 6]!, steps[i % 6]!],
  ),
  ...Array.from({ length: 24 }, (_, i): Rgb => [8 + 10 * i, 8 + 10 * i, 8 + 10 * i]),
]
export const nearestOfAll = (color: Rgb) => 16 + nearestColor(others, color)
export const css = ([r, g, b]: Rgb) => `rgb(${r} ${g} ${b})`
