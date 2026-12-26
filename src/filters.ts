// Filters of 3 x 3 weights that slide over a picture, as in ai's graph.zig, for the figures.
import { share, type Grid } from '~/graph.ts'

/** What a filter finds: a picture that's 2 pixels smaller in both directions. Everything below 0 becomes 0. */
export function slide(picture: ArrayLike<number>, wide: number, weights: ArrayLike<number>, bias = 0): number[] {
  const [to, high] = [wide - 2, picture.length / wide - 2]
  return Array.from({ length: to * high }, (_, i) => {
    const corner = Math.floor(i / to) * wide + (i % to)
    let sum = bias
    for (let k = 0; k < 9; k++) sum += weights[k]! * picture[corner + Math.floor(k / 3) * wide + (k % 3)]!
    return Math.max(0, sum)
  })
}

/** Of every 2 x 2 numbers, the largest one. */
export function pool(picture: readonly number[], wide: number): number[] {
  const to = Math.floor(wide / 2)
  return Array.from({ length: to * Math.floor(picture.length / wide / 2) }, (_, i) => {
    const corner = 2 * Math.floor(i / to) * wide + 2 * (i % to)
    return Math.max(picture[corner]!, picture[corner + 1]!, picture[corner + wide]!, picture[corner + wide + 1]!)
  })
}

/** The probabilities of the ten digits, from a trained network with filters: the filters, the weights, the biases. */
export function look(net: readonly Grid[], picture: readonly number[]): number[] {
  const [filters, weights, biases] = net as [Grid, Grid, Grid]
  const found = Array.from({ length: filters.rows }, (_, f) => {
    const own = filters.values.subarray(10 * f, 10 * f + 10)
    return pool(slide(picture, 28, own, own[9]), 26)
  }).flat()
  const scores = biases.values.slice()
  found.forEach((v, i) => {
    if (v > 0) for (let c = 0; c < 10; c++) scores[c]! += v * weights.values[10 * i + c]!
  })
  return Array.from(scores, (_, digit) => share(scores, digit))
}

/** A picture of 28 x 28, moved by whole pixels. */
export const moved = (picture: readonly number[], right: number, down: number) =>
  picture.map((_, i) => {
    const [x, y] = [(i % 28) - right, Math.floor(i / 28) - down]
    return x < 0 || x > 27 || y < 0 || y > 27 ? 0 : picture[28 * y + x]!
  })
