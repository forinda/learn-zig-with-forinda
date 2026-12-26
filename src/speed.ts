// What step 37 measured: one batch of a 1.3-million-weight model, 12 pieces of writing of 64 words, in milliseconds.

/** The four ways round, as the program prints them. */
export const ways = [
  { softmax: 'per word', loops: 'plain', forward: 286, backward: 16538, step: 39 },
  { softmax: 'per word', loops: 'wide', forward: 178, backward: 17149, step: 42 },
  { softmax: 'once a row', loops: 'plain', forward: 276, backward: 742, step: 43 },
  { softmax: 'once a row', loops: 'wide', forward: 179, backward: 288, step: 46 },
] as const

/** The same batch over several threads, on a machine with six cores and two threads each. */
export const helpers = [
  { threads: 1, batch: 532, alone: 2.8 },
  { threads: 2, batch: 345, alone: 7.9 },
  { threads: 3, batch: 244, alone: 7.3 },
  { threads: 4, batch: 215, alone: 10.6 },
  { threads: 6, batch: 221, alone: 14.2 },
  { threads: 12, batch: 236, alone: 25.4 },
] as const

export const cores = 6
export const weights = 1313920
export const mulAdds = 1057

/** The work the loss asks for, in exp calls, both ways round: one row of scores, `words` of them. */
export const perWord = (words: number, rows = 64) => rows * words * words
export const onceARow = (words: number, rows = 64) => rows * words
