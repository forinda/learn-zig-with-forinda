// The adjective-order writer from ai's step 36, trained, for the figures.
import { softmax, through } from '~/attention.ts'
import { level, pass, sizes, vectors } from '~/blocks.ts'
import { read } from '~/nets/read.ts'
import text from '~/nets/order.ts'

/** The eight kinds of adjective, in the order English puts them. */
export const kinds = ['opinion', 'size', 'age', 'shape', 'colour', 'origin', 'material', 'purpose'] as const

/** Four adjectives of each kind, then the nouns and the words a phrase starts with. */
export const adjectives = [
  ['lovely', 'ugly', 'silly', 'clever'],
  ['big', 'little', 'tall', 'tiny'],
  ['old', 'young', 'new', 'ancient'],
  ['round', 'square', 'flat', 'thin'],
  ['red', 'green', 'blue', 'black'],
  ['French', 'Dutch', 'Greek', 'Welsh'],
  ['wooden', 'metal', 'paper', 'glass'],
  ['racing', 'sleeping', 'writing', 'cooking'],
]
export const nouns = ['knife', 'chair', 'bird', 'hat', 'box', 'dog', 'cup', 'bike']
export const starts = ['the', 'that', 'this']
export const vocabulary = ['.', ...starts, ...adjectives.flat(), ...nouns]
export const firstAdjective = 1 + starts.length
export const firstNoun = firstAdjective + 8 * 4

/** The two pairs of kinds that never stood together while the network was learning. */
export const held: [number, number][] = [
  [1, 4],
  [2, 6],
]

const net = read(text, [[44, 16], ...sizes(16, 2), ...sizes(16, 2), [1, 16], [16, 44]])

/** How likely each next word is, after these. */
function next(words: readonly number[]): number[] {
  const one = pass(net.slice(1, 13), 2, vectors(words, net[0]!))
  const two = pass(net.slice(13, 25), 2, one.rows)
  return softmax(through(level(two.rows.at(-1)!, net[25]!), net[26]!))
}

/** How surprised the network is by a phrase: the sum of the logs of the chances. Nearer to 0 is likelier. */
export function surprise(phrase: readonly number[]): number {
  const read_so_far = [0]
  let sum = 0
  for (const word of [...phrase, 0]) {
    sum += Math.log(next(read_so_far)[word]!)
    read_so_far.push(word)
  }
  return sum
}

/** Of two orders of the same words, which one the network finds likelier. */
export const prefers = (right: readonly number[], wrong: readonly number[]) => surprise(right) > surprise(wrong)

/** A phrase: a start, the adjectives in the order given, and a noun. */
export const phrase = (words: readonly number[], noun = 0) => [1, ...words, firstNoun + noun]

/** The word for kind `kind`, the `which`th of its four. */
export const wordOf = (kind: number, which: number) => firstAdjective + 4 * kind + which
