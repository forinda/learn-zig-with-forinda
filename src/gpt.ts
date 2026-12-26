// The tiny GPT from ai's step 34, trained, for the figures. It reads and writes the 24 words of src/memory.ts.
import { softmax, through } from '~/attention.ts'
import { level, pass, sizes, vectors } from '~/blocks.ts'
import { read } from '~/nets/read.ts'
import text from '~/nets/gpt.ts'

const net = read(text, [[24, 16], ...sizes(16, 2), ...sizes(16, 2), [1, 16], [16, 24]])

/** How likely each word is after these. The first of them is 0, the edge. */
export function next(words: readonly number[]): number[] {
  const one = pass(net.slice(1, 13), 2, vectors(words, net[0]!))
  const two = pass(net.slice(13, 25), 2, one.rows)
  return softmax(through(level(two.rows.at(-1)!, net[25]!), net[26]!))
}

/** A new sentence, without its edges. */
export function write(draw: () => number): number[] {
  const words = [0]
  while (words.length < 10) {
    let left = draw()
    const found = next(words).findIndex((chance) => (left -= chance) < 0)
    if (found === 0) break
    words.push(found < 0 ? 23 : found)
  }
  return words.slice(1)
}
