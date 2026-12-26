// Landscapes seen from above, for the figures (as in ai's gradient.zig): a height for every place, its slopes, and the
// lines of the map.

export type Land = { name: string; at: (x: number, y: number) => number; slopes: (x: number, y: number) => [number, number] }

export const lands: Land[] = [
  { name: 'Bowl', at: (x, y) => x * x + x * y + 2 * y * y, slopes: (x, y) => [2 * x + y, x + 4 * y] },
  { name: 'Valley', at: (x, y) => (x * x) / 10 + y * y, slopes: (x, y) => [x / 5, 2 * y] },
  { name: 'Two hollows', at: (x, y) => (x * x - 4) ** 2 / 16 + y * y, slopes: (x, y) => [((x * x - 4) * x) / 4, 2 * y] },
]

/** The places at one height, as an SVG path: in each small square of the map, the line between its higher and lower corners. */
export function contour(at: Land['at'], height: number, wide: number, high: number, step = 0.2): string {
  let d = ''
  const columns = Math.round((2 * wide) / step)
  const rows = Math.round((2 * high) / step)
  for (let i = 0; i < columns; i++) {
    for (let j = 0; j < rows; j++) {
      const x = -wide + i * step
      const y = -high + j * step
      const corners = [
        [x, y],
        [x + step, y],
        [x + step, y + step],
        [x, y + step],
      ] as const
      const above = corners.map(([a, b]) => at(a, b) - height)
      const cuts: string[] = []
      for (let k = 0; k < 4; k++) {
        const [p, q] = [above[k]!, above[(k + 1) % 4]!]
        if (p > 0 === q > 0) continue
        const [a, b] = [corners[k]!, corners[(k + 1) % 4]!]
        const part = p / (p - q)
        cuts.push(`${(a[0] + (b[0] - a[0]) * part).toFixed(2)} ${(-(a[1] + (b[1] - a[1]) * part)).toFixed(2)}`)
      }
      for (let k = 0; k + 1 < cuts.length; k += 2) d += `M${cuts[k]}L${cuts[k + 1]}`
    }
  }
  return d
}

/** Eight lines, closer together where it's steep. */
export const map = (land: Land, wide: number, high: number) =>
  [0.25, 1, 2.25, 4, 7, 12, 20, 32].map((height) => contour(land.at, height, wide, high)).join('')
