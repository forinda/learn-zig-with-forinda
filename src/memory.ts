// The network with a memory from ai's step 28, trained, for the figures. It reads the neural network project's 24 words.
import { read } from '~/nets/read.ts'
import texts from '~/nets/words.ts'

export const words =
  '. the every that fast tired steep young rider team road bunch climb sprint race ride sees likes wins recover can will near with'.split(
    ' ',
  )
/** How many batches each of the networks has learned from. */
export const batches = [0, 10, 30, 100, 300, 1000]

const nets = texts.map((text) =>
  read(text, [
    [24, 8],
    [8, 8],
    [1, 8],
    [8, 24],
    [1, 24],
  ]).map((grid) => grid.values),
)
const last = nets.length - 1

/** One more word: the new memory is tanh(word W + old memory U + b). */
export function step(memory: readonly number[], word: number, which = last): number[] {
  const [w, u, b] = nets[which]!
  return memory.map((_, k) =>
    Math.tanh(memory.reduce((sum, old, j) => sum + old * u![8 * j + k]!, w![8 * word + k]! + b![k]!)),
  )
}
export const empty: readonly number[] = new Array<number>(8).fill(0)

/** The probability of each word to come next. */
export function next(memory: readonly number[], which = last): number[] {
  const [, , , out, bias] = nets[which]!
  const powers = words.map((_, w) => Math.exp(memory.reduce((sum, v, k) => sum + v * out![24 * k + w]!, bias![w]!)))
  const all = powers.reduce((a, b) => a + b)
  return powers.map((p) => p / all)
}

/** A new sentence, as long as the grammar's longest at most, and one more. */
export function write(draw: () => number, which = last): number[] {
  const out: number[] = []
  let memory = step(empty, 0, which)
  while (out.length < 9) {
    let left = draw()
    const found = next(memory, which).findIndex((p) => (left -= p) < 0)
    const word = found < 0 ? 23 : found
    if (word === 0) break
    out.push(word)
    memory = step(memory, word, which)
  }
  return out
}

// The grammar's six patterns: which words fit at each place, from and up to.
const [det, adj, noun, verb, base, aux, prep, rest] = [
  [1, 4],
  [4, 8],
  [8, 16],
  [16, 19],
  [12, 16],
  [20, 22],
  [22, 24],
  [19, 20],
] as [number, number][]
const patterns = [
  [det, noun, verb, det, noun],
  [det, adj, noun, verb, det, noun],
  [det, noun, verb, det, adj, noun],
  [det, noun, aux, rest],
  [det, adj, noun, aux, base, prep, det, noun],
  [det, noun, aux, base, prep, det, adj, noun],
]
export const allows = (sentence: readonly number[]) =>
  patterns.some(
    (p) => p.length === sentence.length && p.every((slot, i) => sentence[i]! >= slot![0] && sentence[i]! < slot![1]),
  )

/** After reading `sentence`, `answer` comes next. How large is the slope at the memory after each of the words? */
export function influence(sentence: readonly number[], answer: number): number[] {
  const [, u, , out] = nets[last]!
  const memories: number[][] = []
  sentence.forEach((word, i) => memories.push(step(i ? memories[i - 1]! : empty, word)))
  const p = next(memories.at(-1)!).map((v, w) => v - (w === answer ? 1 : 0))
  let slope = empty.map((_, k) => p.reduce((sum, v, w) => sum + v * out![24 * k + w]!, 0))
  const sizes: number[] = []
  for (let i = memories.length - 1; i >= 0; i--) {
    sizes.unshift(Math.hypot(...slope))
    const through = slope.map((s, k) => s * (1 - memories[i]![k]! ** 2))
    slope = slope.map((_, j) => through.reduce((sum, s, k) => sum + s * u![8 * j + k]!, 0))
  }
  return sizes
}
