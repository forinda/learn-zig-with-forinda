// A small neural network that learns a picture (the dashboard page): the same as painter.zig, step 51 of the gfx project.
import { chance, type Photo } from '~/photo.ts'

const between = 48

/** A place from -1 to 1 both ways, as waves of four lengths, and a 1 at the end. */
function inputs(x: number, y: number) {
  const all: number[] = []
  for (let i = 0; i < 4; i++) {
    const k = (Math.PI * 2 ** i) / 2
    all.push(Math.sin(k * x), Math.cos(k * x), Math.sin(k * y), Math.cos(k * y))
  }
  all.push(1)
  return all
}

const sum = (weights: number[], numbers: number[]) => {
  let all = 0
  for (let i = 0; i < weights.length; i++) all += weights[i]! * numbers[i]!
  return all
}

const places = ({ width, height }: { width: number; height: number }) =>
  Array.from({ length: width * height }, (_, i) =>
    inputs((2 * ((i % width) + 0.5)) / width - 1, (2 * (Math.floor(i / width) + 0.5)) / height - 1),
  )

export function painter(goal: Photo) {
  const random = chance(51)
  // Twelve chances added up are nearly a bell curve.
  const some = (size: number) => {
    let all = -6
    for (let i = 0; i < 12; i++) all += random()
    return size * all
  }
  const layer = (neurons: number, count: number, size: number) =>
    Array.from({ length: neurons }, () => Array.from({ length: count }, () => some(size)))
  const first = layer(between, 17, 0.3)
  const second = layer(3, between + 1, 0.05)
  const where = places(goal)
  const order = where.map((_, i) => i)

  function ask(input: number[]) {
    const middle = first.map((weights) => Math.tanh(sum(weights, input)))
    middle.push(1)
    return { middle, answer: second.map((weights) => sum(weights, middle)) }
  }

  return {
    /** Each pixel once, in any order. Returns how wrong it was on average. */
    learn(rate: number) {
      let wrong = 0
      for (let i = order.length - 1; i > 0; i--) {
        const j = Math.floor(random() * (i + 1))
        ;[order[i], order[j]] = [order[j]!, order[i]!]
      }
      for (const i of order) {
        const input = where[i]!
        const { middle, answer } = ask(input)
        const back = new Array<number>(between).fill(0)
        for (let c = 0; c < 3; c++) {
          const off = answer[c]! - goal.data[3 * i + c]! / 255
          const weights = second[c]!
          wrong += (off * off) / 3
          for (let n = 0; n < between; n++) back[n]! += off * weights[n]!
          for (let n = 0; n <= between; n++) weights[n]! -= rate * off * middle[n]!
        }
        for (let n = 0; n < between; n++) {
          const slope = rate * back[n]! * (1 - middle[n]! ** 2)
          const weights = first[n]!
          for (let k = 0; k < 17; k++) weights[k]! -= slope * input[k]!
        }
      }
      return wrong / order.length
    },
    paint(width: number, height: number): Photo {
      const data = places({ width, height }).flatMap((input) =>
        ask(input).answer.map((n) => (n > 0 ? Math.min(Math.round(255 * n), 255) : Number.isNaN(n) ? 255 : 0)),
      )
      return { width, height, data }
    },
  }
}
