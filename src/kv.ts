/**
 * The measurements behind the drawings on A KV cache.
 *
 * All of it printed by `zig build run -Doptimize=ReleaseFast -- grow` and `-- speed` in
 * code/projects/ai/steps/40-a-kv-cache, from the step-25,000 checkpoint, on the machine named on the page.
 */

/** How long one more piece takes, by how much story there is already. Best of five, after a warm-up. */
export const grow: { sofar: number; again: number; store: number }[] = [
  { sofar: 10, again: 0.91, store: 0.13 },
  { sofar: 20, again: 2.22, store: 0.2 },
  { sofar: 40, again: 5.35, store: 0.36 },
  { sofar: 80, again: 12.86, store: 0.46 },
  { sofar: 120, again: 40.56, store: 1.09 },
]

/** A whole story of 50 pieces, told both ways. */
export const story = { again: 324.0, store: 34.6 }

/** Where those 50 pieces went, once the store was in place. The first timing, before `keepMass` was put right. */
export const went = {
  before: { weights: 0.2, model: 28.8, choosing: 464.7 },
  after: { weights: 0.2, model: 28.8, choosing: 8.6 },
}

/** The model's shape, from run.zig. */
export const shape = { words: 2048, size: 64, heads: 8, depth: 5, length: 128 }

/**
 * How many rows of work a story of `pieces` costs, told each way. Reading it all again, the nth piece reads n rows,
 * so the whole story is 1 + 2 + … + n. From the store, each piece reads one row and looks at what is already kept.
 */
export function rows(pieces: number): { again: number; store: number } {
  return { again: (pieces * (pieces + 1)) / 2, store: pieces }
}

/** What the store holds: two numbers for each place, each head of each block, across one head. */
export function held(): number {
  return 2 * shape.heads * shape.depth * shape.length * (shape.size / shape.heads)
}
