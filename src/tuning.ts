/**
 * The measurements behind the drawings on Fine-tuning.
 *
 * Printed by `zig build run -Doptimize=ReleaseFast -- pairs`, `-- tune 1500` and `-- obey` in
 * code/projects/ai/steps/41-fine-tuning, from the step-25,000 checkpoint.
 */

/** Each thing an instruction can ask for: its examples in the tuning set, and how many of 50 tries said it. */
export const things: { word: string; examples: number; before: number; after: number }[] = [
  { word: 'cat', examples: 284, before: 5, after: 10 },
  { word: 'dog', examples: 408, before: 5, after: 7 },
  { word: 'ball', examples: 257, before: 2, after: 8 },
  { word: 'tree', examples: 422, before: 1, after: 12 },
  { word: 'bird', examples: 597, before: 9, after: 8 },
  { word: 'box', examples: 374, before: 4, after: 8 },
  { word: 'cake', examples: 112, before: 1, after: 1 },
  { word: 'car', examples: 657, before: 4, after: 11 },
  { word: 'frog', examples: 109, before: 9, after: 10 },
  { word: 'bear', examples: 332, before: 8, after: 7 },
  { word: 'duck', examples: 102, before: 7, after: 5 },
  { word: 'fish', examples: 233, before: 5, after: 22 },
  { word: 'boat', examples: 159, before: 14, after: 14 },
  { word: 'star', examples: 251, before: 1, after: 2 },
  { word: 'hat', examples: 236, before: 0, after: 5 },
  { word: 'door', examples: 261, before: 2, after: 5 },
  { word: 'flower', examples: 184, before: 3, after: 2 },
  { word: 'apple', examples: 76, before: 0, after: 0 },
]

/** How many tries each thing got, for each model. */
export const tries = 50

/** The two tuning runs, and what they did. `luck` is how often chance alone would give a difference this big. */
export const runs = [
  { steps: 300, held: 2.2815, stories: 2.5925, obeyed: 0.12, luck: 0.0316 },
  { steps: 1500, held: 2.2441, stories: 2.5806, obeyed: 0.152, luck: 0.0 },
]

/** The model before any tuning. */
export const base = { held: 2.4564, stories: 2.6214, obeyed: 0.089 }

/** One example, as `pairs` prints it: what is read, and what is scored. */
export const example = {
  read: 'Tell me about a fish.',
  scored: 'One day, a little fish named Fin was swimming near the shore.',
}

/** Pieces in a window, and how many of them an instruction takes. */
export const window = { length: 128, instruction: 7 }
