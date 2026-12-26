// Text in pieces, as in ai's tokens.zig, for the figures: the commonest pair is joined, again and again.
import story from '../code/projects/ai/steps/27-a-tokenizer/src/story.txt?raw'

export { story }
export type Pair = readonly [number, number]

const bytes = (text: string): number[] => Array.from(new TextEncoder().encode(text))

/** Every place where the two stand next to each other becomes a single number. */
export function join(tokens: readonly number[], [a, b]: Pair, number: number): number[] {
  const out: number[] = []
  for (let i = 0; i < tokens.length; i++) {
    const both = tokens[i] === a && tokens[i + 1] === b
    out.push(both ? number : tokens[i]!)
    if (both) i++
  }
  return out
}

function commonest(tokens: readonly number[]): Pair | undefined {
  const counts = new Map<number, number>()
  for (let i = 0; i + 1 < tokens.length; i++) {
    const key = tokens[i]! * 65536 + tokens[i + 1]!
    counts.set(key, (counts.get(key) ?? 0) + 1)
  }
  let [best, most] = [Infinity, 1]
  for (const [key, count] of counts)
    if (count > most || (count === most && count > 1 && key < best)) [best, most] = [key, count]
  return most > 1 ? [Math.floor(best / 65536), best % 65536] : undefined
}

/** All pairs that come up twice in the story, in order, and how many tokens it has after each of them. */
export const { pairs, lengths } = (() => {
  const pairs: Pair[] = []
  let tokens = bytes(story)
  const lengths = [tokens.length]
  for (let pair = commonest(tokens); pair; pair = commonest(tokens)) {
    tokens = join(tokens, pair, 256 + pairs.length)
    pairs.push(pair)
    lengths.push(tokens.length)
  }
  return { pairs, lengths }
})()

/** The text as numbers, with 256 single bytes and the first `count` pairs. */
export const encode = (text: string, count = pairs.length): number[] =>
  pairs.slice(0, count).reduce((tokens, pair, i) => join(tokens, pair, 256 + i), bytes(text))

const inside = (token: number): number[] => (token < 256 ? [token] : pairs[token - 256]!.flatMap(inside))

/** What a token stands for. A byte that's only a part of a letter is shown as its number. */
export function piece(token: number): string {
  try {
    return new TextDecoder('utf-8', { fatal: true }).decode(Uint8Array.from(inside(token)))
  } catch {
    return `<${inside(token)
      .map((byte) => byte.toString(16))
      .join(' ')}>`
  }
}

/** Pieces laid out in lines of `wide` characters: where each one starts and ends, cut where a line is full. */
export function layout(tokens: readonly number[], wide: number) {
  const boxes: { x: number; y: number; text: string; odd: boolean }[] = []
  let at = 0
  tokens.forEach((token, i) => {
    let letters = Array.from(piece(token).replace(/\n/g, '⏎'))
    while (letters.length) {
      const room = wide - (at % wide)
      const part = letters.slice(0, room)
      boxes.push({ x: at % wide, y: Math.floor(at / wide), text: part.join(''), odd: i % 2 === 1 })
      letters = letters.slice(room)
      at += part.length
    }
  })
  return boxes
}
