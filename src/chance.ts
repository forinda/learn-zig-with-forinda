// Numbers by chance for the figures. The same seed always gives the same row, so the page built beforehand and the one in the
// browser agree (as in ai's sample.zig).

/** Any number from 0 up to 1, all equally likely (mulberry32). */
export function chance(seed: number): () => number {
  let state = seed | 0
  return () => {
    state = (state + 0x6d2b79f5) | 0
    let t = Math.imul(state ^ (state >>> 15), 1 | state)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}
