// The words of the neural network project with the numbers its tagger learned for them (as in ai's words.zig).

export const words: [string, number[]][] = [
  ['.', [-0.092, 0.396, -0.723, 0.53, -0.511, -0.058, 0.704, -0.061]],
  ['the', [-0.04, 0.125, 0.531, 0.365, -0.807, 0.679, -0.81, -0.523]],
  ['every', [0.031, 0.135, 0.574, 0.378, -0.777, 0.771, -0.769, -0.56]],
  ['that', [-0.058, 0.239, 0.491, 0.432, -0.68, 0.785, -0.838, -0.459]],
  ['fast', [0.103, -0.091, 0.417, 0.075, 0.003, -0.14, 0, 0.128]],
  ['tired', [0.134, -0.147, 0.351, 0.247, 0.084, -0.18, -0.043, 0.065]],
  ['steep', [-0.034, -0.316, 0.381, 0.195, -0.002, -0.317, -0.068, 0.08]],
  ['young', [0.056, -0.179, 0.36, 0.113, 0.006, -0.181, -0.005, 0.016]],
  ['rider', [0.051, -0.009, 0.1, -0.408, 0.282, -0.148, -0.351, -0.083]],
  ['team', [0.129, -0.208, 0.124, -0.467, 0.267, -0.216, -0.174, -0.216]],
  ['road', [-0.043, -0.011, 0.097, -0.38, 0.351, -0.073, -0.307, -0.124]],
  ['bunch', [0.014, -0.156, 0.194, -0.464, 0.297, -0.128, -0.179, -0.008]],
  ['climb', [0.087, -0.315, 0.249, -0.623, 0.431, -0.053, -0.217, 0.22]],
  ['sprint', [0.024, -0.256, 0.107, -0.638, 0.407, -0.147, -0.307, 0.112]],
  ['race', [0.121, -0.295, 0.189, -0.391, 0.543, -0.096, -0.205, 0.187]],
  ['ride', [0.147, -0.371, 0.253, -0.495, 0.547, -0.004, -0.185, 0.249]],
  ['sees', [-0.122, -0.078, -0.456, -0.07, -0.337, 0.102, 0.882, 0.441]],
  ['likes', [-0.014, -0.052, -0.71, -0.072, -0.287, 0.186, 0.703, 0.505]],
  ['wins', [-0.169, 0.046, -0.657, -0.183, -0.409, 0.06, 0.686, 0.448]],
  ['recover', [0.083, -0.27, 0.224, -0.26, 0.03, -0.054, 0.401, 0.685]],
  ['can', [-0.719, 0.203, -0.957, -0.061, 0.034, 0.052, 0.955, -0.182]],
  ['will', [-0.765, 0.236, -1.022, 0, 0.201, 0.136, 0.925, -0.19]],
  ['near', [0.35, 0.588, -0.023, 0.977, -0.298, -0.463, -0.075, -0.499]],
  ['with', [0.292, 0.404, -0.066, 0.952, -0.311, -0.365, -0.088, -0.614]],
]

const dot = (a: number[], b: number[]) => a.reduce((sum, n, i) => sum + n * b[i]!, 0)

/** The two directions in which the words differ most, found as in ai's eigen.zig: multiply again and again. */
export function directions(rows: number[][]): [number[], number[]] {
  const middle = rows[0]!.map((_, i) => rows.reduce((sum, row) => sum + row[i]!, 0) / rows.length)
  const centred = rows.map((row) => row.map((n, i) => n - middle[i]!))
  const found: number[][] = []
  for (let k = 0; k < 2; k++) {
    let v = middle.map((_, i) => 1 / (i + 1))
    for (let round = 0; round < 500; round++) {
      for (const f of found) v = v.map((n, i) => n - dot(v, f) * f[i]!)
      // The covariance times v, without ever writing the matrix down.
      const next = v.map((_, i) => centred.reduce((sum, row) => sum + row[i]! * dot(row, v), 0))
      const length = Math.hypot(...next)
      v = next.map((n) => n / length)
    }
    found.push(v)
  }
  return [found[0]!, found[1]!]
}
