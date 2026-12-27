/**
 * Step 38: the training run. The schedule is the same arithmetic as `run.zig`; the losses are what the real run
 * printed, and the conversion between vocabularies uses step 35's measured piece lengths.
 */

/** The rate at step `at` of a run of `steps`: up for `warm` steps, then a cosine fall to the floor. */
export function rate(at: number, steps: number, warm = 200, top = 1e-3, floor = 1e-4) {
  if (at < warm) return (top * (at + 1)) / warm
  const through = Math.min(1, (at - warm) / (steps - warm))
  return floor + 0.5 * (top - floor) * (1 + Math.cos(Math.PI * through))
}

/** A loss in nats a piece, with the cutting divided out. */
export function bitsPerCharacter(nats: number, bytes: number) {
  return nats / Math.LN2 / bytes
}

/** And back: what a run over pieces of `bytes` has to reach to read the same. */
export function natsPerPiece(bits: number, bytes: number) {
  return bits * Math.LN2 * bytes
}

/** The 260K model's published loss, and the vocabulary it was measured over. */
export const published = { nats: 1.297, pieces: 512, bytes: 2.37 }

/** What that reading asks of a run over this course's 2,048 pieces. */
export const target = natsPerPiece(bitsPerCharacter(published.nats, published.bytes), 3.92)

/**
 * The real run's loss, as the mean over each block of 2,000 steps. The program prints a reading every 10 steps and
 * they swing about 0.2 either way, so a single reading says more about which windows that batch drew than about the
 * model; the mean is what the curve actually looks like.
 */
export const curve: { at: number; loss: number }[] = [
  { at: 2000, loss: 4.3858 },
  { at: 4000, loss: 3.1423 },
  { at: 6000, loss: 2.9756 },
  { at: 8000, loss: 2.8718 },
  { at: 10000, loss: 2.813 },
  { at: 12000, loss: 2.7812 },
  { at: 14000, loss: 2.7373 },
  { at: 16000, loss: 2.7137 },
  { at: 18000, loss: 2.6969 },
  { at: 20000, loss: 2.6758 },
  { at: 22000, loss: 2.652 },
  { at: 24000, loss: 2.6429 },
  { at: 26000, loss: 2.623 },
  { at: 28000, loss: 2.6118 },
  { at: 30000, loss: 2.614 },
  { at: 32000, loss: 2.5966 },
  { at: 34000, loss: 2.5785 },
  { at: 36000, loss: 2.5664 },
  { at: 38000, loss: 2.562 },
  { at: 40000, loss: 2.5537 },
  { at: 42000, loss: 2.5363 },
  { at: 44000, loss: 2.5345 },
  { at: 46000, loss: 2.5261 },
  { at: 48000, loss: 2.5203 },
  { at: 50000, loss: 2.5113 },
  { at: 52000, loss: 2.5125 },
  { at: 54000, loss: 2.5106 },
  { at: 56000, loss: 2.5073 },
  { at: 58000, loss: 2.5033 },
  { at: 60000, loss: 2.5046 },
]

/** What the whole run cost, and what it reached. */
export const finished = {
  steps: 60000,
  hours: 10.2,
  best: 2.204, // the lowest single training reading
  held: 2.4823, // `check` on text the run never learned from
  bits: 0.9136, // the same loss, with the cutting divided out
}

/** The first steps after a stop at 60,000, carried on both ways, from the program's `jolt`. */
export const jolt: { step: number; everything: number; weights: number }[] = [
  { step: 1, everything: 2.6489, weights: 2.6489 },
  { step: 2, everything: 2.5981, weights: 2.5969 },
  { step: 3, everything: 2.5599, weights: 2.5601 },
  { step: 4, everything: 2.4839, weights: 2.4843 },
  { step: 5, everything: 2.4907, weights: 2.4908 },
  { step: 6, everything: 2.4644, weights: 2.4647 },
  { step: 7, everything: 2.4021, weights: 2.4039 },
  { step: 8, everything: 2.6258, weights: 2.6289 },
  { step: 9, everything: 2.5169, weights: 2.5191 },
  { step: 10, everything: 2.5201, weights: 2.5212 },
  { step: 11, everything: 2.5852, weights: 2.589 },
  { step: 12, everything: 2.4784, weights: 2.4813 },
]
