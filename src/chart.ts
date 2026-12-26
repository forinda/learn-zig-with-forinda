// Axes with round numbers, for the figures (as in gfx's chart.zig).

/** The next larger one of 1, 2, 5, 10, 20, 50 and so on, or of 0.5, 0.2, 0.1. */
export function round(rough: number) {
  const ten = 10 ** Math.floor(Math.log10(rough))
  return ([1, 2, 5].find((some) => some * ten >= rough * 0.999) ?? 10) * ten
}
/** Round numbers around all of these, with about so many steps. */
export function axis(numbers: readonly number[], steps: number) {
  let [low, high] = [Math.min(...numbers), Math.max(...numbers)]
  if (high - low < 1e-6) [low, high] = [low - 1, high + 1]
  const step = round((high - low) / steps)
  return { low: step * Math.floor(low / step), high: step * Math.ceil(high / step), step }
}
