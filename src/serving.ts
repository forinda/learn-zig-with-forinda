/**
 * The measurements behind the drawings on Serving it over HTTP.
 *
 * From `zig build run -Doptimize=ReleaseFast -- waiting 60` and `-- listen 8123` in
 * code/projects/ai/steps/46-serving, with the requests made from another program on the same machine.
 * The box is a Ryzen 5 5600G: 6 cores, 12 threads.
 */

export const model = { step: 25000, weights: 509888, bytes: 4079104 }

/**
 * What a second person asking costs, beside the weights they share. The cache is the part that is easy to count;
 * it is not the whole cost. `perReader` is measured instead: the server's own memory with that many readers
 * mid-story, less its idle memory, divided by the readers.
 */
export const cache = { numbers: 81920, bytes: 655360, shareOfModel: 0.161 }
export const perReader: { readers: number; peakKb: number; eachKb: number }[] = [
  { readers: 1, peakKb: 2684, eachKb: 2684 },
  { readers: 4, peakKb: 10344, eachKb: 2586 },
  { readers: 8, peakKb: 16304, eachKb: 2038 },
  { readers: 16, peakKb: 29740, eachKb: 1859 },
]
/** The measured marginal reader, as a share of the model's 4,079,104 bytes. */
export const readerShareOfModel = 0.47

/** In the program, with no network in the way: when the first word exists, and when the last one does. */
export const inProcess = { firstMs: 0.2, wholeMs: 14.5, wordsASecond: 4138.8 }

/**
 * Over a socket, measured by when the first `data:` line arrives against when the last one does. Two runs of the
 * same server: `flushed` empties both buffers, `buffered` only the outer one, which is the bug the step is about.
 * Each run's own pair of numbers, so the two are never read across.
 */
export const overTheWire: { words: number; flushed: { first: number; last: number }; buffered: { first: number; last: number } }[] = [
  { words: 20, flushed: { first: 2.4, last: 6.6 }, buffered: { first: 7.0, last: 7.0 } },
  { words: 60, flushed: { first: 2.3, last: 17.1 }, buffered: { first: 18.5, last: 18.5 } },
  { words: 127, flushed: { first: 1.8, last: 33.0 }, buffered: { first: 45.6, last: 73.7 } },
]

/** Several people asking at once, each for a 60-word story. `story` is the median one's whole wait. */
export const atOnce: { readers: number; first: number; story: number; wall: number; wordsASecond: number }[] = [
  { readers: 1, first: 9.6, story: 23.0, wall: 24.1, wordsASecond: 2488.9 },
  { readers: 2, first: 2.6, story: 16.8, wall: 17.6, wordsASecond: 6832.8 },
  { readers: 4, first: 2.9, story: 22.5, wall: 27.1, wordsASecond: 8848.4 },
  { readers: 8, first: 3.8, story: 32.0, wall: 35.1, wordsASecond: 13679.1 },
  { readers: 16, first: 6.5, story: 50.2, wall: 83.1, wordsASecond: 11553.7 },
]

/** The machine the numbers came from. */
export const box = { cores: 6, threads: 12 }
