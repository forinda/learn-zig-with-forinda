// The network of ai's sight.zig, already trained, for the figures: it says which of ten things is in a small photo.
import { pool } from '~/filters.ts'
import { share, type Grid } from '~/graph.ts'
import { make, type Photo } from '~/photo.ts'
import { read } from '~/nets/read.ts'
import weights from '~/nets/sight.ts'

export const things = ['plane', 'car', 'bird', 'cat', 'deer', 'dog', 'frog', 'horse', 'ship', 'truck'] as const

const net = read(
  weights,
  [8, 16, 32]
    .flatMap((count, stage): [number, number][] => {
      const before = [3, 8, 16][stage]!
      return [before, count, count].map((layers) => [count, 9 * layers + 1])
    })
    .concat([
      [512, 10],
      [1, 10],
    ]),
)

/** Every filter slides over all layers at once. The edge counts as 0, so the size stays the same. */
function slide(pictures: readonly number[][], wide: number, filters: Grid): number[][] {
  return Array.from({ length: filters.rows }, (_, f) => {
    const own = filters.values.subarray(f * filters.cols, (f + 1) * filters.cols)
    const out = new Array<number>(wide * wide).fill(own[filters.cols - 1]!)
    pictures.forEach((picture, layer) => {
      for (let k = 0; k < 9; k++) {
        const [weight, down, right] = [own[9 * layer + k]!, Math.floor(k / 3) - 1, (k % 3) - 1]
        for (let y = Math.max(0, -down); y < wide - Math.max(0, down); y++)
          for (let x = Math.max(0, -right); x < wide - Math.max(0, right); x++)
            out[y * wide + x]! += weight * picture[(y + down) * wide + x + right]!
      }
    })
    return out
  })
}
const relu = (pictures: readonly number[][]) => pictures.map((picture) => picture.map((v) => Math.max(0, v)))

/** The probabilities of the ten things in a photo of 32 x 32 pixels. */
export function look({ data }: Photo): number[] {
  let x = [0, 1, 2].map((k) => Array.from({ length: 1024 }, (_, i) => (4 * data[3 * i + k]!) / 255 - 2))
  for (let stage = 0; stage < 3; stage++) {
    const wide = 32 >> stage
    x = relu(slide(x, wide, net[3 * stage]!)).map((picture) => pool(picture, wide))
    const more = slide(relu(slide(x, wide / 2, net[3 * stage + 1]!)), wide / 2, net[3 * stage + 2]!)
    x = x.map((picture, f) => picture.map((v, i) => v + more[f]![i]!))
  }
  const scores = net[10]!.values.slice()
  relu(x)
    .flat()
    .forEach((v, i) => {
      for (let c = 0; c < 10; c++) scores[c]! += v * net[9]!.values[10 * i + c]!
    })
  return Array.from(scores, (_, thing) => share(scores, thing))
}

/** The photo with a grey square over it, 8 pixels wide. */
export const covered = ({ data }: Photo, top: number, left: number): Photo =>
  make(32, 32, (x, y) => {
    if (y >= top && y < top + 8 && x >= left && x < left + 8) return [128, 128, 128]
    const i = 3 * (32 * y + x)
    return [data[i]!, data[i + 1]!, data[i + 2]!]
  })

/**
 * A square of any photo with 32 x 32 pixels, each the average of all that it stands for. `size` is its part of the shorter
 * side, `right` and `down` move its middle by parts of that side. Outside of the photo, the last pixel repeats.
 */
export function small(photo: Photo, size = 1, right = 0, down = 0): Photo {
  const short = Math.min(photo.width, photo.height)
  const side = Math.max(1, Math.round(size * short))
  const left = Math.round((photo.width - side) / 2 + right * short)
  const top = Math.round((photo.height - side) / 2 + down * short)
  const piece = (i: number): [number, number] => {
    const from = Math.floor((i * side) / 32)
    return [from, Math.max(from + 1, Math.floor(((i + 1) * side) / 32))]
  }
  const inside = (v: number, all: number) => Math.max(0, Math.min(all - 1, v))
  return make(32, 32, (x, y) => {
    const [[x0, x1], [y0, y1]] = [piece(x), piece(y)]
    const sums = [0, 0, 0]
    for (let j = y0; j < y1; j++)
      for (let i = x0; i < x1; i++) {
        const at = 3 * (inside(top + j, photo.height) * photo.width + inside(left + i, photo.width))
        for (let k = 0; k < 3; k++) sums[k]! += photo.data[at + k]!
      }
    const mean = (sum: number) => Math.round(sum / ((x1 - x0) * (y1 - y0)))
    return [mean(sums[0]!), mean(sums[1]!), mean(sums[2]!)]
  })
}
