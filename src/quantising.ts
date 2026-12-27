/**
 * The measurements behind the drawings on Quantising to four bits.
 *
 * Printed by `zig build run -Doptimize=ReleaseFast -- levels`, `-- squash 60`, `-- parts` and `-- shrunk` in
 * code/projects/ai/steps/44-quantising, on the model at step 25,000.
 */

/** The model being squashed. */
export const model = { step: 25000, weights: 509888, fullBytes: 4079104 }

/** Its loss on held-back text with the weights as trained, f64. */
export const asTrained = 2.6246

/**
 * Every weight stored as one of sixteen levels, with one f32 scale per block. A smaller block is finer and costs
 * more scales; `risen` is how much the loss on held-back text went up.
 */
export const blocks: { block: number; bytes: number; smaller: number; loss: number; risen: number }[] = [
  { block: 8, bytes: 509888, smaller: 8.0, loss: 2.7982, risen: 0.1736 },
  { block: 16, bytes: 382416, smaller: 10.7, loss: 2.8598, risen: 0.2352 },
  { block: 32, bytes: 318680, smaller: 12.8, loss: 2.9107, risen: 0.2861 },
  { block: 64, bytes: 286812, smaller: 14.2, loss: 2.9792, risen: 0.3545 },
  { block: 128, bytes: 270900, smaller: 15.1, loss: 3.009, risen: 0.3844 },
  { block: 1024, bytes: 257232, smaller: 15.9, loss: 3.1782, risen: 0.5536 },
]

/** Squashing one part of the model at a time, at a block of 32. */
export const parts = [
  { name: 'the embedding', weights: 131072, risen: 0.0354 },
  { name: 'every block', weights: 247744, risen: 0.1981 },
  { name: 'the unembedding', weights: 131072, risen: 0.0493 },
  { name: 'all of it', weights: 509888, risen: 0.2861 },
]

/** The three parts' damage added up, against doing all of it at once. Nearly the same: the damage is additive. */
export const addedUp = 0.0354 + 0.1981 + 0.0493

/** The same opening, continued by each model, top-k with k = 40. */
export const wrote = {
  full: 'Once upon a time there was a big, red car. The turtle was very beautiful. The string would grow and the stream belongled to a woman. Suddenly the mouse stumbled in a peanut and he was too excited.',
  four: 'Once upon a time there was a sweet boy who was sick. He wanted to make a promise for anything. He asked for food for many memmerles and things all he was. The boy and his mom were very mad.',
}

/** What a weight costs to store, in bytes, counting its share of the block's scale. */
export function perWeight(block: number): number {
  return 0.5 + 4 / block
}
