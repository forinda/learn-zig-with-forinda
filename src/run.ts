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

/** The loss every 2,000 steps of the real run, as the program printed it. Filled in when the run finished. */
export const curve: { at: number; loss: number }[] = []

/** The first steps after a stop, carried on both ways. Filled in from the program's `jolt`. */
export const jolt: { step: number; everything: number; weights: number }[] = []
