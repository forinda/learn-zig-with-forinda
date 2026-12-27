/**
 * The measurements behind the drawings on Preferences.
 *
 * Printed by `zig build run -Doptimize=ReleaseFast -- choosing`, `-- teach 400 <rate> <beta>` and `-- obey` in
 * code/projects/ai/steps/43-preferences. Every run starts from step 41's fine-tuned model, tuned.net, and runs
 * 400 steps over the same pairs.
 */

/** Where every run starts: the fine-tuned model, before any preference training. */
export const start = { prefers: 0.42, stories: 2.5806 }

/**
 * The controlled series: one beta, four rates. `prefers` is how often the model scores the better answer of a
 * held-back pair above the worse one; `stories` is its loss on plain text, which is what notices a model being
 * spent rather than improved.
 */
export const curve: { rate: number; label: string; prefers: number; stories: number; broken: boolean }[] = [
  { rate: 3e-5, label: '3e-5', prefers: 0.425, stories: 2.6052, broken: false },
  { rate: 1e-4, label: '1e-4', prefers: 0.47, stories: 2.8357, broken: false },
  { rate: 3e-4, label: '3e-4', prefers: 0.535, stories: 3.6782, broken: false },
  { rate: 1e-3, label: '1e-3', prefers: 0.64, stories: 15.5883, broken: true },
]

/** The same trade at other betas: holding the model closer does not buy a way out of it. */
export const others = [
  { rate: '1e-4', beta: 0.5, prefers: 0.44, stories: 2.662, broken: false },
  { rate: '3e-4', beta: 0.5, prefers: 0.49, stories: 3.0909, broken: false },
  { rate: '1e-3', beta: 0.5, prefers: 0.725, stories: null, broken: true },
  { rate: '1e-3', beta: 1.0, prefers: 0.505, stories: 12.8389, broken: true },
]

/** The beta the series holds fixed. */
export const beta = 0.1

/** How often each model, asked for a thing, wrote a story containing it. From `obey`, 900 tries each. */
export const obeyed = { base: 0.089, tuned: 0.152, liked: 0.0 }

/** What the model that reached 72.5% on preferences writes. */
export const wrote = 'Once upon a time!ked! C!!!!!"!!!!!! You!!" it,!!!her!ked!!!!! This!ked!! John!!!ked!!'

/** One pair, as `choosing` prints it. */
export const example = {
  asked: 'Tell me about a cat.',
  better: 'Once upon a time, there was a little white cat named Fluffy. Fluffy loved to play with her best friend, a small boy named Timmy.',
  worse: 'Once upon a time, there was a clever little dog named Max. Max loved to run and play with his friends in the park.',
}

/** The pairs, and how often the model picked well before any preference training. */
export const pairs = { made: 16999, held: 1888, beforeAnything: 0.45 }
