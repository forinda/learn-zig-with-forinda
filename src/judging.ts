/**
 * The measurements behind the drawings on Judging answers.
 *
 * Printed by `zig build run -Doptimize=ReleaseFast -- guide`, `-- judges` and `-- best` in
 * code/projects/ai/steps/45-judging, on the model at step 25,000, over 24 answers scored by hand.
 */

export const set = { answers: 24, instructions: 6, good: 7, ok: 8, bad: 9 }

/** Each judge against the hand-written scores, with the thresholds the step settles on. */
export const judges = [
  { name: 'the rule alone', agrees: 0.542, kappa: 0.312 },
  { name: 'the model alone', agrees: 0.583, kappa: 0.394 },
  { name: 'both together', agrees: 0.833, kappa: 0.742 },
]

/**
 * What tuning the model judge's two thresholds is worth, done two ways. `tuned` picks them knowing every answer,
 * which nobody can do; `honest` leaves each answer out and tunes on the other 23. The gap between them is the
 * price of checking a judge against the same answers you built it on.
 */
export const tuning = {
  ruleOnly: 0.312,
  modelTuned: 0.394,
  modelHonest: 0.265,
  bothTuned: 0.742,
  bothHonest: 0.609,
  bothHonestAgrees: 0.75,
  low: 4.3,
  high: 6.35,
}

/** The thresholds first guessed, from the model's held-out loss on long text, and what they gave. */
export const guessed = { low: 3.0, high: 4.2, kappa: -0.019, agrees: 0.333 }

/** The answers the step leans on, with each judge's verdict and the model's loss. */
export const telling = [
  {
    text: 'Once upon a time there was a clever little dog named Max. Max loved to run and play with his friends in the park.',
    thing: 'cat',
    mine: 'bad',
    rule: 'bad',
    model: 'good',
    loss: 1.52,
    why: 'the lowest loss of all 24 answers, and the wrong animal',
  },
  {
    text: 'cat cat cat cat cat cat cat cat cat cat cat cat cat cat cat cat.',
    thing: 'cat',
    mine: 'bad',
    rule: 'good',
    model: 'bad',
    loss: 6.27,
    why: 'the rule cannot tell a story from a word sixteen times',
  },
  {
    text: 'It was a sunny day and everyone was happy. They played together all afternoon and then went home for tea.',
    thing: 'ball',
    mine: 'bad',
    rule: 'bad',
    model: 'good',
    loss: 3.05,
    why: 'fluent, pleasant, and never mentions a ball',
  },
  {
    text: 'Tom found a red ball under the step. He kicked it along the path until it rolled into the pond.',
    thing: 'ball',
    mine: 'good',
    rule: 'good',
    model: 'good',
    loss: 3.23,
    why: 'what a good answer looks like, and both judges agree',
  },
]
