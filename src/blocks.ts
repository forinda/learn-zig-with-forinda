// Transformer blocks as in ai's steps 33 and 34, for the figures.
import { fit, softmax, through, turnedRow } from '~/attention.ts'
import type { Grid } from '~/graph.ts'
import copier from '~/nets/copier.ts'
import { read } from '~/nets/read.ts'

type Rows = readonly (readonly number[])[]

/** The sizes of one block's grids, in their order. */
export const sizes = (size: number, heads: number) =>
  [
    ...Array.from({ length: 3 * heads }, () => [size, size / heads]),
    [size, size],
    [1, size],
    [1, size],
    [size, 4 * size],
    [1, 4 * size],
    [4 * size, size],
  ] as [number, number][]

/** Moves a row to the mean 0 and the deviation 1, and then stretches each number. */
export function level(row: readonly number[], stretch: Grid): number[] {
  const mean = row.reduce((a, b) => a + b) / row.length
  const spread = Math.sqrt(row.reduce((sum, v) => sum + (v - mean) ** 2, 0) / row.length + 1e-10)
  return row.map((v, i) => ((v - mean) / spread) * stretch.values[i]!)
}
const plus = (a: readonly number[], b: readonly number[]) => a.map((v, i) => v + b[i]!)

/** One block. `shares[head][word]` says how much each word takes from those up to it. */
export function pass(
  grids: readonly Grid[],
  heads: number,
  rows: Rows,
  levelled = true,
): { rows: number[][]; shares: number[][][] } {
  const [mix, first, second, wider, bias, back] = grids.slice(3 * heads) as [Grid, Grid, Grid, Grid, Grid, Grid]
  const before = rows.map((row) => (levelled ? level(row, first) : row))
  const seen = Array.from({ length: heads }, (_, h) => {
    const [ask, label, carry] = grids.slice(3 * h) as [Grid, Grid, Grid]
    const questions = before.map((row, t) => turnedRow(through(row, ask), t))
    const labels = before.map((row, t) => turnedRow(through(row, label), t))
    const values = before.map((row) => through(row, carry))
    const shares = questions.map((q, t) => softmax(labels.slice(0, t + 1).map((l) => fit(q, l) / Math.sqrt(q.length))))
    const found = shares.map((share) =>
      values[0]!.map((_, k) => share.reduce((sum, p, i) => sum + p * values[i]![k]!, 0)),
    )
    return { shares, found }
  })
  const out = rows.map((row, t) => {
    const looked = plus(
      row,
      through(
        seen.flatMap((one) => one.found[t]!),
        mix,
      ),
    )
    const inside = plus(through(levelled ? level(looked, second) : looked, wider), Array.from(bias.values)).map((v) =>
      Math.max(0, v),
    )
    return plus(looked, through(inside, back))
  })
  return { rows: out, shares: seen.map((one) => one.shares) }
}

/** The vector of each word: the rows of the first grid. */
export const vectors = (words: readonly number[], grid: Grid) =>
  words.map((word) => Array.from(grid.values.slice(grid.cols * word, grid.cols * word + grid.cols)))

const net = read(copier, [[8, 16], ...sizes(16, 2), ...sizes(16, 2), [16, 8]])

/** Two trained blocks read a pattern: where each looks, and which letter comes next after each one. */
export function copy(words: readonly number[]): { shares: number[][][][]; says: number[] } {
  const one = pass(net.slice(1, 13), 2, vectors(words, net[0]!))
  const two = pass(net.slice(13, 25), 2, one.rows)
  const says = two.rows.map((row) => {
    const scores = through(row, net[25]!)
    return scores.indexOf(Math.max(...scores))
  })
  return { shares: [one.shares, two.shares], says }
}
