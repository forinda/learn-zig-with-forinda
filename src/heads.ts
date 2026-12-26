// The network with four attention heads from ai's step 31, trained, for the figures. It reads the 24 words of src/memory.ts.
import { fit, softmax, through } from '~/attention.ts'
import type { Grid } from '~/graph.ts'
import { read } from '~/nets/read.ts'
import text from '~/nets/speaker.ts'

export const heads = 4
const grids = read(text, [[24, 16], ...Array.from({ length: 12 }, () => [16, 4] as const), [16, 16], [16, 24], [1, 24]])
const [vectors, mix, out, bias] = [grids[0]!, grids[13]!, grids[14]!, grids[15]!]

/** For the last of the words: what each head takes from each word, and the chances of the next one. A head can be off. */
export function look(words: readonly number[], off = -1): { shares: number[][]; next: number[] } {
  const rows = words.map((word) => Array.from(vectors.values.slice(16 * word, 16 * word + 16)))
  const last = rows.at(-1)!
  const seen = Array.from({ length: heads }, (_, h) => {
    const [ask, label, carry] = grids.slice(1 + 3 * h) as [Grid, Grid, Grid]
    const question = through(last, ask)
    const shares = softmax(rows.map((row) => fit(question, through(row, label)) / 2)) // the root of 4
    const values = rows.map((row) => through(row, carry))
    return {
      shares,
      found: question.map((_, k) =>
        h === off
          ? 0
          : fit(
              shares,
              values.map((value) => value[k]!),
            ),
      ),
    }
  })
  const found = through(
    seen.flatMap((one) => one.found),
    mix,
  )
  const scores = through(
    last.map((v, k) => v + found[k]!),
    out,
  ).map((v, w) => v + bias.values[w]!)
  return { shares: seen.map((one) => one.shares), next: softmax(scores) }
}
