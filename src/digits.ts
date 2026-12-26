// Digits drawn with a few strokes, for the figures: each one a little different, as if written by hand. They have the size of
// MNIST's pictures (28 x 28, the digit in the middle 20 x 20) but none of them is from there.

type Point = readonly [number, number]

/** The strokes of each digit, in a box from 0 to 1. y goes down. */
const strokes: readonly (readonly (readonly Point[])[])[] = [
  [
    [
      [0.55, 0],
      [0.2, 0.15],
      [0.08, 0.5],
      [0.22, 0.88],
      [0.5, 1],
      [0.8, 0.85],
      [0.92, 0.5],
      [0.8, 0.13],
      [0.55, 0],
    ],
  ],
  [
    [
      [0.56, 0],
      [0.52, 0.5],
      [0.46, 1],
    ],
  ],
  [
    [
      [0.12, 0.2],
      [0.35, 0.02],
      [0.7, 0.05],
      [0.82, 0.28],
      [0.6, 0.6],
      [0.1, 0.97],
      [0.5, 0.95],
      [0.92, 0.97],
    ],
  ],
  [
    [
      [0.15, 0.08],
      [0.55, 0],
      [0.82, 0.2],
      [0.65, 0.42],
      [0.4, 0.48],
      [0.75, 0.55],
      [0.88, 0.78],
      [0.6, 1],
      [0.1, 0.94],
    ],
  ],
  [
    [
      [0.2, 0],
      [0.12, 0.3],
      [0.14, 0.52],
      [0.5, 0.55],
      [0.85, 0.48],
    ],
    [
      [0.8, 0],
      [0.76, 0.5],
      [0.7, 1],
    ],
  ],
  [
    [
      [0.25, 0.02],
      [0.2, 0.25],
      [0.18, 0.45],
      [0.55, 0.42],
      [0.85, 0.62],
      [0.75, 0.92],
      [0.4, 1],
      [0.1, 0.9],
    ],
    [
      [0.25, 0.02],
      [0.55, 0.03],
      [0.88, 0],
    ],
  ],
  [
    [
      [0.7, 0],
      [0.35, 0.25],
      [0.12, 0.65],
      [0.3, 0.97],
      [0.65, 0.97],
      [0.82, 0.72],
      [0.6, 0.54],
      [0.2, 0.68],
    ],
  ],
  [
    [
      [0.08, 0.05],
      [0.5, 0.05],
      [0.88, 0.04],
      [0.65, 0.45],
      [0.42, 1],
    ],
  ],
  [
    [
      [0.75, 0.12],
      [0.45, 0],
      [0.2, 0.18],
      [0.4, 0.42],
      [0.75, 0.65],
      [0.78, 0.9],
      [0.48, 1],
      [0.18, 0.88],
      [0.25, 0.62],
      [0.6, 0.42],
      [0.8, 0.2],
      [0.75, 0.12],
    ],
  ],
  [
    [
      [0.82, 0.18],
      [0.5, 0],
      [0.18, 0.2],
      [0.28, 0.46],
      [0.6, 0.45],
      [0.82, 0.18],
      [0.78, 0.55],
      [0.66, 1],
    ],
  ],
]

/** A smooth line through all points (Catmull-Rom, as in Drawing). */
function smooth(points: readonly Point[]): Point[] {
  const out: Point[] = []
  for (let i = 0; i + 1 < points.length; i++) {
    const [a, b, c, d] = [
      points[Math.max(0, i - 1)]!,
      points[i]!,
      points[i + 1]!,
      points[Math.min(points.length - 1, i + 2)]!,
    ]
    for (let k = 0; k < 6; k++) {
      const t = k / 6
      const at = (n: 0 | 1) =>
        0.5 *
        (2 * b[n] +
          (c[n] - a[n]) * t +
          (2 * a[n] - 5 * b[n] + 4 * c[n] - d[n]) * t * t +
          (3 * b[n] - a[n] - 3 * c[n] + d[n]) * t ** 3)
      out.push([at(0), at(1)])
    }
  }
  return [...out, points.at(-1)!]
}

export const SIDE = 28

/** Lines as a picture: 784 numbers from 0 to 1, row by row. The digit is made 20 pixels large, and its middle is moved to the picture's. */
export function picture(lines: readonly (readonly Point[])[], pen = 1.15): number[] {
  const all = lines.flat()
  if (!all.length) return Array.from({ length: SIDE * SIDE }, () => 0)
  const ends = ([0, 1] as const).map(
    (n) => [Math.min(...all.map((p) => p[n])), Math.max(...all.map((p) => p[n]))] as const,
  )
  const scale = 18 / Math.max(ends[0]![1] - ends[0]![0], ends[1]![1] - ends[1]![0], 0.01)
  const paint = (left: number, top: number) => {
    const moved = lines.map((line) =>
      line.map(([x, y]) => [(x - ends[0]![0]) * scale + left, (y - ends[1]![0]) * scale + top] as const),
    )
    return Array.from({ length: SIDE * SIDE }, (_, i) => {
      const [x, y] = [(i % SIDE) + 0.5, Math.floor(i / SIDE) + 0.5]
      let near = Infinity
      for (const line of moved)
        for (let k = 0; k < line.length; k++) {
          const [a, b] = [line[k]!, line[Math.min(k + 1, line.length - 1)]!]
          const [dx, dy] = [b[0] - a[0], b[1] - a[1]]
          const t = Math.max(0, Math.min(1, ((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy || 1)))
          near = Math.min(near, Math.hypot(x - a[0] - t * dx, y - a[1] - t * dy))
        }
      return Math.max(0, Math.min(1, pen + 0.5 - near))
    })
  }
  // First anywhere, to find the middle of the ink, and then where that middle is the picture's.
  const first = paint(5, 5)
  const ink = first.reduce((sum, v) => sum + v, 0)
  const middle = (of: (i: number) => number) => first.reduce((sum, v, i) => sum + v * (of(i) + 0.5), 0) / ink
  return paint(5 + 14 - middle((i) => i % SIDE), 5 + 14 - middle((i) => Math.floor(i / SIDE)))
}

/** The lines of a digit, written a bit differently each time. `draw` gives numbers from 0 to 1. */
export function written(which: number, draw: () => number): Point[][] {
  const some = (much: number) => (2 * draw() - 1) * much
  const [lean, wide, turn] = [some(0.25), 0.75 + some(0.15), some(0.12)]
  return strokes[which]!.map((line) =>
    smooth(
      line.map(([x, y]) => {
        const [u, v] = [(x - 0.5) * wide + some(0.035) - lean * (y - 0.5), y - 0.5 + some(0.035)]
        return [u * Math.cos(turn) - v * Math.sin(turn), u * Math.sin(turn) + v * Math.cos(turn)]
      }),
    ),
  )
}

export const digit = (which: number, draw: () => number) => picture(written(which, draw), 0.9 + 0.5 * draw())

/** Squares for all numbers of the same brightness: a path for each of eight steps. Far fewer elements than a square for each pixel. */
export function shades(pixels: readonly number[], wide: number, size = 1): string[] {
  const out = Array.from({ length: 8 }, () => '')
  pixels.forEach((v, i) => {
    const step = Math.min(8, Math.ceil(v * 8))
    if (step > 0) out[step - 1] += `M${(i % wide) * size} ${Math.floor(i / wide) * size}h${size}v${size}h${-size}z`
  })
  return out
}
