// The graph of ai's graph.zig, for the figures: it writes down every operation, and finds the slopes from the end back.

export type Grid = { rows: number; cols: number; values: Float64Array; slopes: Float64Array }

export const make = (rows: number, cols: number, value: (i: number) => number = () => 0): Grid => ({
  rows,
  cols,
  values: Float64Array.from({ length: rows * cols }, (_, i) => value(i)),
  slopes: new Float64Array(rows * cols),
})

/** Softmax for one of the scores. */
export const share = (scores: Float64Array, which: number) =>
  1 / scores.reduce((sum, score) => sum + Math.exp(score - scores[which]!), 0)

export class Graph {
  private back: (() => void)[] = []

  /** `b` may have a single row, for all rows of `a`. */
  add(a: Grid, b: Grid): Grid {
    const n = b.values.length
    const out = make(a.rows, a.cols, (i) => a.values[i]! + b.values[i % n]!)
    this.back.push(() =>
      out.slopes.forEach((s, i) => {
        a.slopes[i]! += s
        b.slopes[i % n]! += s
      }),
    )
    return out
  }

  times(a: Grid, b: Grid): Grid {
    const n = b.values.length
    const out = make(a.rows, a.cols, (i) => a.values[i]! * b.values[i % n]!)
    this.back.push(() =>
      out.slopes.forEach((s, i) => {
        a.slopes[i]! += s * b.values[i % n]!
        b.slopes[i % n]! += s * a.values[i]!
      }),
    )
    return out
  }

  dot(a: Grid, b: Grid): Grid {
    const out = make(a.rows, b.cols)
    const each = (visit: (i: number, j: number, k: number) => void) => {
      for (let r = 0; r < a.rows; r++)
        for (let k = 0; k < a.cols; k++)
          for (let c = 0; c < b.cols; c++) visit(r * b.cols + c, r * a.cols + k, k * b.cols + c)
    }
    each((o, i, j) => (out.values[o]! += a.values[i]! * b.values[j]!))
    this.back.push(() =>
      each((o, i, j) => {
        a.slopes[i]! += out.slopes[o]! * b.values[j]!
        b.slopes[j]! += out.slopes[o]! * a.values[i]!
      }),
    )
    return out
  }

  tanh(a: Grid): Grid {
    const out = make(a.rows, a.cols, (i) => Math.tanh(a.values[i]!))
    this.back.push(() => out.slopes.forEach((s, i) => (a.slopes[i]! += s * (1 - out.values[i]! ** 2))))
    return out
  }

  /** Softmax, and then the average of -ln p. */
  cost(scores: Grid, answers: readonly number[]): Grid {
    const row = (r: number) => scores.values.subarray(r * scores.cols, (r + 1) * scores.cols)
    const out = make(
      1,
      1,
      () => answers.reduce((sum, answer, r) => sum - Math.log(share(row(r), answer)), 0) / answers.length,
    )
    this.back.push(() =>
      answers.forEach((answer, r) => {
        for (let c = 0; c < scores.cols; c++)
          scores.slopes[r * scores.cols + c]! +=
            (out.slopes[0]! * (share(row(r), c) - (c === answer ? 1 : 0))) / answers.length
      }),
    )
    return out
  }

  backward(last: Grid) {
    last.slopes[0] = 1
    for (const one of this.back.reverse()) one()
  }
}

/** Weights and biases for layers of these sizes, in turns. */
export function weights(sizes: readonly number[], normal: () => number): Grid[] {
  return sizes.slice(1).flatMap((to, i) => [make(sizes[i]!, to, () => normal() / Math.sqrt(sizes[i]!)), make(1, to)])
}

/** The scores for each row of inputs, with tanh between the layers. */
export function forward(graph: Graph, params: readonly Grid[], inputs: Grid): Grid {
  let x = inputs
  for (let i = 0; i < params.length; i += 2) {
    x = graph.add(graph.dot(x, params[i]!), params[i + 1]!)
    if (i + 2 < params.length) x = graph.tanh(x)
  }
  return x
}

/** One step downhill, and all slopes back to 0. */
export function step(params: readonly Grid[], rate: number) {
  for (const { values, slopes } of params) {
    values.forEach((_, i) => (values[i]! -= rate * slopes[i]!))
    slopes.fill(0)
  }
}
