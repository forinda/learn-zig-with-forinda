// Small colour pictures of 32 x 32 pixels, painted with sums, for the figures. They stand in for CIFAR-10's photos.
import { chance } from '~/chance.ts'
import { make, type Photo, type Rgb } from '~/photo.ts'

export const names = ['ship', 'plane', 'car', 'frog'] as const

const between = (a: Rgb, b: Rgb, t: number): Rgb => [
  a[0] + (b[0] - a[0]) * t,
  a[1] + (b[1] - a[1]) * t,
  a[2] + (b[2] - a[2]) * t,
]
const box = (x: number, y: number, left: number, top: number, right: number, bottom: number) =>
  x >= left && x <= right && y >= top && y <= bottom
const round = (x: number, y: number, cx: number, cy: number, rx: number, ry: number) =>
  ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1

const painters: readonly ((x: number, y: number) => Rgb)[] = [
  // A ship: sky, sea, a red hull, a white cabin and a funnel.
  (x, y) => {
    if (box(x, y, 17, 6, 20, 11)) return [214, 96, 52]
    if (box(x, y, 10, 11, 23, 16)) return y > 13 && y < 15 && x % 3 < 1.2 ? [60, 80, 110] : [238, 238, 232]
    if (y >= 16 && y < 22 && x > 3 + (y - 16) * 0.7 && x < 30 - (y - 16) * 0.9)
      return y > 20 ? [120, 30, 34] : [176, 44, 44]
    return y < 19
      ? between([120, 170, 222], [206, 226, 240], y / 19)
      : between([44, 104, 140], [18, 54, 88], (y - 19) / 13)
  },
  // A plane that climbs.
  (x, y) => {
    const [u, v] = [(x - 16) * 0.96 - (y - 16) * 0.28, (x - 16) * 0.28 + (y - 16) * 0.96]
    if (round(u, v, 0, 0, 13, 2.3)) return v < 0.6 ? [242, 244, 246] : [186, 192, 202]
    if (u > -4 && u < 4 && v > 0 && v < 8 && u < 4 - v * 0.9 && u > 1 - v * 1.1) return [150, 158, 172]
    if (u < -8 && u > -13 && v < 0 && v > -6 && u < -8 + v * 0.7) return [38, 84, 168]
    return between([72, 132, 208], [168, 204, 238], y / 32)
  },
  // A car on a road, in front of a field.
  (x, y) => {
    if (round(x, y, 9, 23, 3, 3) || round(x, y, 23, 23, 3, 3))
      return round(x, y, x < 16 ? 9 : 23, 23, 1.2, 1.2) ? [170, 170, 176] : [26, 26, 30]
    if (y > 11 && y < 17 && x > 9 + (17 - y) * 0.6 && x < 23 - (17 - y) * 0.6)
      return Math.abs(x - 16) < 0.7 || y < 12.5 ? [186, 34, 40] : [150, 196, 220]
    if (box(x, y, 3, 16, 29, 23)) return y > 21 ? [140, 24, 30] : [206, 42, 48]
    return y < 9 ? [178, 208, 232] : y < 19 ? between([110, 158, 74], [78, 128, 60], (y - 9) / 10) : [96, 98, 104]
  },
  // A frog in the leaves.
  (x, y) => {
    for (const eye of [10, 21]) {
      if (round(x, y, eye, 11, 1.3, 1.3)) return [18, 22, 18]
      if (round(x, y, eye, 11, 2.8, 2.8)) return [222, 196, 70]
    }
    if (round(x, y, 15.5, 18, 7, 1) && y > 18) return [70, 92, 34]
    if (round(x, y, 15.5, 18, 11, 8)) return y > 21 ? [198, 214, 130] : [112, 172, 56]
    if (round(x, y, 5, 25, 4, 3) || round(x, y, 26, 25, 4, 3)) return [90, 146, 46]
    return between([36, 58, 30], [84, 74, 42], y / 32)
  },
]

/** The scenes, with the noise of a cheap camera. */
export const scenes: readonly Photo[] = painters.map((paint, k) => {
  const draw = chance(40 + k)
  return make(32, 32, (x, y) => {
    const by = 14 * (draw() - 0.5)
    const [r, g, b] = paint(x + 0.5, y + 0.5)
    const byte = (v: number) => Math.round(Math.max(0, Math.min(255, v + by)))
    return [byte(r), byte(g), byte(b)]
  })
})

/** Turned over, or moved by some pixels. At the edge, the last pixel repeats. */
export const varied = ({ data }: Photo, turn: boolean, right: number, down: number): Photo =>
  make(32, 32, (x, y) => {
    const inside = (v: number) => Math.max(0, Math.min(31, v))
    const [from, row] = [inside(x - right), inside(y - down)]
    const i = 3 * (32 * row + (turn ? 31 - from : from))
    return [data[i]!, data[i + 1]!, data[i + 2]!]
  })
