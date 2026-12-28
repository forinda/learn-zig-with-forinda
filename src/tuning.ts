/**
 * The measurements behind the drawings on Fine-tuning.
 *
 * Printed by `zig build run -Doptimize=ReleaseFast -- pairs`, `-- tune 1500` and `-- obey` in
 * code/projects/ai/steps/41-fine-tuning, from the step-25,000 checkpoint.
 */

/** Each thing an instruction can ask for: its examples in the tuning set, and how many of 50 tries said it. */
export const things: { word: string; examples: number; before: number; after: number }[] = [
  { word: 'cat', examples: 255, before: 5, after: 13 },
  { word: 'dog', examples: 409, before: 5, after: 7 },
  { word: 'ball', examples: 257, before: 2, after: 10 },
  { word: 'tree', examples: 422, before: 1, after: 9 },
  { word: 'bird', examples: 599, before: 9, after: 12 },
  { word: 'box', examples: 377, before: 4, after: 9 },
  { word: 'cake', examples: 114, before: 1, after: 1 },
  { word: 'car', examples: 658, before: 4, after: 12 },
  { word: 'frog', examples: 95, before: 9, after: 9 },
  { word: 'bear', examples: 332, before: 8, after: 13 },
  { word: 'duck', examples: 91, before: 7, after: 6 },
  { word: 'fish', examples: 204, before: 5, after: 19 },
  { word: 'boat', examples: 144, before: 14, after: 13 },
  { word: 'star', examples: 171, before: 1, after: 1 },
  { word: 'hat', examples: 183, before: 0, after: 2 },
  { word: 'door', examples: 263, before: 2, after: 6 },
  { word: 'flower', examples: 184, before: 3, after: 2 },
  { word: 'apple', examples: 76, before: 0, after: 1 },
]

/** How many tries each thing got, for each model. */
export const tries = 50

/** The two tuning runs, and what they did. `luck` is how often chance alone would give a difference this big. */
export const runs = [
  { steps: 300, held: 2.2349, stories: 2.5977, obeyed: 0.121, luck: 0.0253 },
  { steps: 1500, held: 2.195, stories: 2.5866, obeyed: 0.161, luck: 0.0 },
]

/** The model before any tuning. */
export const base = { held: 2.4008, stories: 2.626, obeyed: 0.089 }

/** One example, as `pairs` prints it: what is read, and what is scored. */
export const example = {
  read: 'Tell me about a fish.',
  scored: 'One day, a little fish named Fin was swimming near the shore.',
}

/** Pieces in a window, and how many of them an instruction takes. */
export const window = { length: 128, instruction: 7 }
