// The attention head from ai's step 30, trained, for the figures. Words 0 to 3 are the colours to remember, 4 to 7 say
// nothing, and 8 asks.
import type { Grid } from '~/graph.ts'
import { read } from '~/nets/read.ts'
import text from '~/nets/finder.ts'

/** Shares that add up to 1. */
export function softmax(scores: readonly number[]): number[] {
  const most = Math.max(...scores)
  const powers = scores.map((score) => Math.exp(score - most))
  const sum = powers.reduce((a, b) => a + b)
  return powers.map((power) => power / sum)
}

/** A row of numbers times a grid of weights. */
export const through = (row: readonly number[], grid: Grid) =>
  Array.from({ length: grid.cols }, (_, c) => row.reduce((sum, v, r) => sum + v * grid.values[r * grid.cols + c]!, 0))
export const fit = (a: readonly number[], b: readonly number[]) => a.reduce((sum, v, i) => sum + v * b[i]!, 0)

const [vectors, ask, label, carry, out] = read(text, [
  [9, 16],
  [16, 16],
  [16, 16],
  [16, 16],
  [16, 9],
]) as [Grid, Grid, Grid, Grid, Grid]

/** What the last of the words takes from each of them, and which word it says then. */
export function look(words: readonly number[]): { shares: number[]; says: number } {
  const rows = words.map((word) => Array.from(vectors.values.slice(16 * word, 16 * word + 16)))
  const question = through(rows.at(-1)!, ask)
  const shares = softmax(rows.map((row) => fit(question, through(row, label)) / 4)) // the root of 16
  const values = rows.map((row) => through(row, carry))
  const found = values[0]!.map((_, k) => values.reduce((sum, value, i) => sum + shares[i]! * value[k]!, 0))
  const scores = through(found, out)
  return { shares, says: scores.indexOf(Math.max(...scores)) }
}

/** Numbers in pairs, as arrows, turned by their place. Each further pair turns more slowly. */
export const turnedRow = (row: readonly number[], place: number) =>
  row.map((v, i) => {
    const angle = place * 100 ** ((-2 * Math.floor(i / 2)) / row.length)
    return i % 2
      ? Math.sin(angle) * row[i - 1]! + Math.cos(angle) * v
      : Math.cos(angle) * v - Math.sin(angle) * row[i + 1]!
  })
