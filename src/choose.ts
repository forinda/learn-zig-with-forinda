/**
 * One real row from the model, for the drawings on Choosing words well.
 *
 * Printed by `zig build run -- row` in code/projects/ai/steps/39-choosing-words-well, from the step-25,000
 * checkpoint, after the opening "Once upon a time there was a little". The scores are what the model gives; the
 * shares below are worked out from them here, the same way the Zig does, so a drawing can never drift from it.
 */

/** A piece and the score the model gave it. `pupp` and `bun` are pieces, not words: the cutting from step 35. */
export const row: { piece: string; score: number }[] = [
  { piece: 'girl', score: 12.213 },
  { piece: 'boy', score: 11.099 },
  { piece: 'girl.', score: 10.774 },
  { piece: 'boy.', score: 9.273 },
  { piece: 'bird', score: 8.779 },
  { piece: 'bird.', score: 8.701 },
  { piece: 'rabbit', score: 8.291 },
  { piece: 'bunny', score: 8.225 },
  { piece: 'pupp', score: 7.803 },
  { piece: 'dog', score: 7.775 },
  { piece: 'bun', score: 7.744 },
  { piece: 'fish', score: 7.604 },
  { piece: 'bear', score: 7.519 },
  { piece: 'mouse', score: 7.478 },
]

/** What the 2,034 pieces below these 14 hold between them, so the drawings add up to 1. */
export const rest = 0.1152

/** Softmax, as graph.zig's `shares` does it: the highest score taken off first, so `exp` never runs away. */
export function shares(scores: number[]): number[] {
  const most = Math.max(...scores)
  const out = scores.map((score) => Math.exp(score - most))
  const sum = out.reduce((a, b) => a + b, 0)
  return out.map((one) => one / sum)
}

/** The row's shares at a given heat, the 14 shown pieces and the rest of the field as one last bar. */
export function atHeat(heat: number): number[] {
  const scores = row.map((one) => one.score)
  const all = heat <= 0 ? scores.map((_, i) => (i === 0 ? 1 : 0)) : [...scores, tailScore()].map((s) => s / heat)
  return heat <= 0 ? [...all, 0] : shares(all)
}

/**
 * The score one stand-in piece needs so that, among these 14, it comes out holding `rest`: the whole tail of the
 * field as one bar, so a picture adds to 1. Worked out from the softmax itself rather than guessed, because a
 * drawing that disagrees with the row above it is worse than no drawing.
 */
function tailScore(): number {
  const scores = row.map((one) => one.score)
  const most = Math.max(...scores)
  const sum = scores.reduce((total, score) => total + Math.exp(score - most), 0)
  return most + Math.log((rest / (1 - rest)) * sum)
}

/** Only the `k` highest, their shares worked out again among themselves. */
export function topK(chances: number[], k: number): number[] {
  const cut = [...chances].sort((a, b) => b - a)[k - 1] ?? 0
  let taken = 0
  const kept = chances.map((chance) => (chance >= cut && taken++ < k ? chance : 0))
  const sum = kept.reduce((a, b) => a + b, 0)
  return kept.map((one) => one / sum)
}

/** The fewest pieces whose shares reach `mass`, counted down from the highest. */
export function nucleus(chances: number[], mass: number): { kept: number[]; count: number } {
  const order = chances.map((chance, at) => ({ chance, at })).sort((a, b) => b.chance - a.chance)
  let sum = 0
  let count = 0
  for (const one of order) {
    count += 1
    sum += one.chance
    if (sum >= mass) break
  }
  const inside = new Set(order.slice(0, count).map((one) => one.at))
  const kept = chances.map((chance, at) => (inside.has(at) ? chance : 0))
  const total = kept.reduce((a, b) => a + b, 0)
  return { kept: kept.map((one) => one / total), count }
}
