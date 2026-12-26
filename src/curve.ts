import { chance } from '~/chance.ts'

export type Point = readonly [x: number, y: number]

/** What's really behind the points. */
export const truth = (x: number) => Math.sin(4 * x)

/** Points around the truth, one in each slice from -1 to 1. */
export function points(draw: () => number, count: number, noise = 0.3): Point[] {
  const normal = () => Math.sqrt(-2 * Math.log(1 - draw())) * Math.cos(2 * Math.PI * draw())
  return Array.from({ length: count }, (_, i) => {
    const x = (2 * (i + draw())) / count - 1
    return [x, truth(x) + noise * normal()] as const
  })
}

/** `points` with a seed, so that they're the same on each visit. */
export const seeded = (seed: number, count: number, noise = 0.3) => points(chance(seed), count, noise)

/** The bias and the weights of x, x² and so on with the smallest loss + hold × (weights squared). */
export function fit(all: readonly Point[], power: number, hold = 0): number[] {
  const size = power + 1
  const rows = Array.from({ length: size }, () => new Array<number>(size + 1).fill(0))
  for (const [x, y] of all) {
    const powers = [1]
    for (let i = 1; i < size; i++) powers.push(powers[i - 1]! * x)
    for (let i = 0; i < size; i++) {
      for (let j = 0; j < size; j++) rows[i]![j]! += (powers[i]! * powers[j]!) / all.length
      rows[i]![size]! += (powers[i]! * y) / all.length
    }
  }
  for (let i = 1; i < size; i++) rows[i]![i]! += Math.max(hold, 1e-10)
  for (let i = 0; i < size; i++) {
    let top = i
    for (let r = i + 1; r < size; r++) if (Math.abs(rows[r]![i]!) > Math.abs(rows[top]![i]!)) top = r
    ;[rows[i], rows[top]] = [rows[top]!, rows[i]!]
    for (let r = 0; r < size; r++) {
      if (r === i) continue
      const times = rows[r]![i]! / rows[i]![i]!
      for (let c = i; c <= size; c++) rows[r]![c]! -= times * rows[i]![c]!
    }
  }
  return rows.map((row, i) => row[size]! / row[i]!)
}

export const at = (weights: readonly number[], x: number) => weights.reduceRight((sum, w) => sum * x + w, 0)

export const loss = (weights: readonly number[], all: readonly Point[]) => all.reduce((sum, [x, y]) => sum + (at(weights, x) - y) ** 2, 0) / all.length

/** A curve as the points of a polyline, from -1 to 1. */
export const trace = (of: (x: number) => number) =>
  Array.from({ length: 101 }, (_, i) => i / 50 - 1).map((x) => x.toFixed(2) + ',' + (-Math.max(-9, Math.min(9, of(x)))).toFixed(3)).join(' ')
