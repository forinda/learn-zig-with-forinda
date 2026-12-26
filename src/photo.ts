/** Photos for the image processing figures: made with sums, changed with sums, and shown as an image. */

/** Three numbers from 0 to 255 for each pixel, row after row. */
export type Photo = { width: number; height: number; data: number[] }
export type Rgb = readonly [number, number, number]

/** How much light a number stands for, from 0 to 1, and back (as in gfx's light.zig). */
export const amount = (n: number) => (n <= 10.31475 ? n / 255 / 12.92 : ((n / 255 + 0.055) / 1.055) ** 2.4)
export const numberFor = (some: number) => {
  const light = Math.min(Math.max(some, 0), 1)
  return Math.round(255 * (light <= 0.0031308 ? light * 12.92 : 1.055 * light ** (1 / 2.4) - 0.055))
}
/** How bright a colour looks, as light from 0 to 1. */
export const brightness = ([r, g, b]: Rgb) => 0.2126 * amount(r) + 0.7152 * amount(g) + 0.0722 * amount(b)

export const at = (photo: Photo, x: number, y: number): Rgb => {
  const i = 3 * (y * photo.width + x)
  return [photo.data[i]!, photo.data[i + 1]!, photo.data[i + 2]!]
}

export function make(width: number, height: number, colorAt: (x: number, y: number) => Rgb): Photo {
  const data: number[] = []
  for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) data.push(...colorAt(x, y))
  return { width, height, data }
}

/** Numbers that look like chance, from 0 to 1, and are the same each time. */
export function chance(seed: number) {
  let n = seed
  return () => {
    n = (n * 1103515245 + 12345) % 2147483648
    return n / 2147483648
  }
}

const gold: Rgb = [226, 180, 84]
const copper: Rgb = [205, 125, 85]
const silver: Rgb = [208, 211, 216]
const table: Rgb = [70, 88, 82]

/** The coins of gfx's coins.zig, for a photo of 80 x 60: middle, radius and colour. */
export const coins = [
  [14, 14, 8, gold],
  [38, 11, 6, copper],
  [61, 15, 9, silver],
  [27, 30, 7, silver],
  [50, 34, 8, gold],
  [71, 40, 6, copper],
  [12, 47, 9, gold],
  [68, 54, 5, silver],
  [34, 49, 6, copper],
  [44.6, 51, 5, silver],
] as const

/** Coins on a table, with a lamp on the left and the noise of a cheap camera. */
export function coinPhoto(width = 40, height = 30, noise = 0.12): Photo {
  const random = chance(38)
  return make(width, height, (i, j) => {
    const x = ((i + 0.5) * 80) / width
    const y = ((j + 0.5) * 60) / height
    let color = table
    let shine = 1
    for (const [cx, cy, radius, metal] of coins) {
      const from = Math.hypot(x - cx, y - cy)
      if (from > radius) continue
      color = metal
      shine = Math.min((from > radius - 1.2 ? 0.75 : 1) * (1 - (0.18 * (x - cx + (y - cy))) / radius), 1)
      break
    }
    const part = shine * (1 - (0.6 * x) / 80) * (1 + noise * (2 * random() - 1))
    return [numberFor(amount(color[0]) * part), numberFor(amount(color[1]) * part), numberFor(amount(color[2]) * part)]
  })
}

/** One grey number for each pixel. */
export const grayNumbers = ({ data }: Photo) =>
  Array.from({ length: data.length / 3 }, (_, i) =>
    numberFor(brightness([data[3 * i]!, data[3 * i + 1]!, data[3 * i + 2]!])),
  )
/** A grey photo from one number for each pixel. */
export const fromGray = (width: number, height: number, numbers: number[]): Photo => ({
  width,
  height,
  data: numbers.flatMap((n) => [n, n, n]),
})
/** How often there's each number from 0 to 255. */
export function histogram(numbers: number[]) {
  const counts = Array.from({ length: 256 }, () => 0)
  for (const n of numbers) counts[n]! += 1
  return counts
}
/** The histogram as bars of four numbers each, 64 of them: an SVG path in a box. */
export function bars(counts: number[], x: number, y: number, width: number, height: number) {
  const groups = Array.from({ length: 64 }, (_, i) => counts.slice(4 * i, 4 * i + 4).reduce((a, b) => a + b, 0))
  // A single huge bar would press all the others flat.
  const most = Math.max(...groups.toSorted((a, b) => b - a).slice(2), 1)
  const w = width / 64
  return groups
    .map((some, i) => {
      const h = Math.min(some / most, 1) * height
      return h > 0 ? `M${(x + i * w).toFixed(3)} ${y + height}v${-h.toFixed(3)}h${w.toFixed(3)}v${h.toFixed(3)}z` : ''
    })
    .join('')
}
/** The best cut between dark and bright (as in gfx's levels.zig). */
export function split(counts: number[]) {
  const all = counts.reduce((a, b) => a + b, 0)
  const sum = counts.reduce((a, some, n) => a + some * n, 0)
  let [best, at, dark, darkSum] = [-1, 0, 0, 0]
  counts.forEach((some, n) => {
    dark += some
    darkSum += some * n
    const bright = all - dark
    if (dark === 0 || bright === 0) return
    const good = dark * bright * ((sum - darkSum) / bright - darkSum / dark) ** 2
    if (good > best) [best, at] = [good, n]
  })
  return at
}

/** In another size: each new pixel takes the nearest old one (as in gfx's resize.zig, like the two below). */
export const nearest = (old: Photo, width: number, height: number) =>
  make(width, height, (x, y) =>
    at(old, Math.floor(((x + 0.5) * old.width) / width), Math.floor(((y + 0.5) * old.height) / height)),
  )
/** Each new pixel mixes the four old ones around it. */
export const between = (old: Photo, width: number, height: number) =>
  make(width, height, (i, j) => {
    const place = (k: number, from: number, to: number) => Math.min(Math.max(((k + 0.5) * from) / to - 0.5, 0), from - 1)
    const [x, y] = [place(i, old.width, width), place(j, old.height, height)]
    const [a, b] = [Math.floor(x), Math.floor(y)]
    const four = [
      [a, b, (1 - x + a) * (1 - y + b)],
      [Math.min(a + 1, old.width - 1), b, (x - a) * (1 - y + b)],
      [a, Math.min(b + 1, old.height - 1), (1 - x + a) * (y - b)],
      [Math.min(a + 1, old.width - 1), Math.min(b + 1, old.height - 1), (x - a) * (y - b)],
    ] as const
    const one = (k: 0 | 1 | 2) => numberFor(four.reduce((sum, [p, q, part]) => sum + part * amount(at(old, p, q)[k]), 0))
    return [one(0), one(1), one(2)]
  })
/** Each new pixel is the middle of all the old ones that it covers. */
export const average = (old: Photo, width: number, height: number) =>
  make(width, height, (i, j) => {
    const [across, down] = [old.width / width, old.height / height]
    const [left, top] = [i * across, j * down]
    const sum = [0, 0, 0]
    let all = 0
    for (let y = Math.floor(top); y < Math.min(top + down, old.height); y++)
      for (let x = Math.floor(left); x < Math.min(left + across, old.width); x++) {
        const part =
          (Math.min(x + 1, left + across) - Math.max(x, left)) * (Math.min(y + 1, top + down) - Math.max(y, top))
        if (part <= 0) continue
        const color = at(old, x, y)
        for (const k of [0, 1, 2] as const) sum[k]! += part * amount(color[k])
        all += part
      }
    return [numberFor(sum[0]! / all), numberFor(sum[1]! / all), numberFor(sum[2]! / all)]
  })

/** A piece of a photo. */
export const crop = (old: Photo, left: number, top: number, width: number, height: number) =>
  make(width, height, (x, y) => at(old, left + x, top + y))

/** One number for each pixel, which may also be a fraction or less than 0 (as in gfx's filter.zig). */
export type Plane = { width: number; height: number; values: number[] }

/** Each new value is a sum of the old one and its neighbours, each with a weight. Past the edge, the edge counts. */
export function filter(old: Plane, width: number, height: number, weights: readonly number[]): Plane {
  const { width: w, height: h, values } = old
  const [left, top] = [(width - 1) / 2, (height - 1) / 2]
  return {
    width: w,
    height: h,
    values: values.map((_, i) => {
      const [x, y] = [i % w, Math.floor(i / w)]
      let sum = 0
      for (let k = 0; k < weights.length; k++) {
        const p = Math.min(Math.max(x + (k % width) - left, 0), w - 1)
        const q = Math.min(Math.max(y + Math.floor(k / width) - top, 0), h - 1)
        sum += weights[k]! * values[q * w + p]!
      }
      return sum
    }),
  }
}
/** Weights in a row that fall off like a bell, and together they're 1. */
export function bell(radius: number) {
  const wide = Math.max(radius / 2.5, 0.01)
  const row = Array.from({ length: 2 * radius + 1 }, (_, i) => Math.exp(-(((i - radius) / wide) ** 2) / 2))
  const sum = row.reduce((a, b) => a + b, 0)
  return row.map((weight) => weight / sum)
}
export function blur(old: Plane, radius: number) {
  const weights = bell(radius)
  return filter(filter(old, weights.length, 1, weights), 1, weights.length, weights)
}
/** How steeply it gets brighter to the right and downwards, and the edges in it (as in gfx's edges.zig). */
export function edges(photo: Photo, radius: number) {
  const gray: Plane = { width: photo.width, height: photo.height, values: grayNumbers(photo).map((n) => n / 255) }
  const soft = blur(gray, radius)
  const right = filter(soft, 3, 3, [-1, 0, 1, -2, 0, 2, -1, 0, 1]).values
  const down = filter(soft, 3, 3, [-1, -2, -1, 0, 0, 0, 1, 2, 1]).values
  const steep = right.map((x, i) => Math.hypot(x, down[i]!))
  const value = (x: number, y: number) =>
    steep[Math.min(Math.max(y, 0), gray.height - 1) * gray.width + Math.min(Math.max(x, 0), gray.width - 1)]!
  const ridges = steep.map((here, i) => {
    if (here === 0) return 0
    const [x, y] = [i % gray.width, Math.floor(i / gray.width)]
    const [dx, dy] = [Math.round(right[i]! / here), Math.round(down[i]! / here)]
    return here > value(x - dx, y - dy) + 1e-4 && here + 1e-4 >= value(x + dx, y + dy) ? here : 0
  })
  return { soft, steep, ridges, way: right.map((x, i) => (Math.atan2(down[i]!, x) * 180) / Math.PI) }
}
/** A line starts where a ridge is steeper than `high`, and goes on as long as it's steeper than `low`. */
export function follow(ridges: number[], width: number, low: number, high: number) {
  const edge = ridges.map(() => false)
  const waiting: number[] = []
  const add = (i: number) => {
    edge[i] = true
    waiting.push(i)
  }
  ridges.forEach((some, i) => {
    if (some <= high || edge[i]) return
    add(i)
    for (let j = waiting.pop(); j !== undefined; j = waiting.pop())
      for (const dy of [-1, 0, 1])
        for (const dx of [-1, 0, 1]) {
          const x = (j % width) + dx
          const near = j + dy * width + dx
          if (x >= 0 && x < width && near >= 0 && near < edge.length && !edge[near] && ridges[near]! > low) add(near)
        }
  })
  return edge
}

/** Which colour of the palette is closest (as in gfx's few.zig, like the two below). */
export function nearestColor(palette: readonly Rgb[], [r, g, b]: Rgb) {
  let [best, least] = [0, Infinity]
  palette.forEach(([pr, pg, pb], i) => {
    const apart = (r - pr) ** 2 + (g - pg) ** 2 + (b - pb) ** 2
    if (apart < least) [best, least] = [i, apart]
  })
  return best
}
/** Only colours of the palette, and what's missing is passed on to the neighbours that are still to come. */
export function dither(old: Photo, palette: readonly Rgb[]): Photo {
  const owed = old.data.map(() => 0)
  return make(old.width, old.height, (x, y) => {
    const i = 3 * (y * old.width + x)
    const wanted = at(old, x, y).map((n, k) => Math.min(Math.max(amount(n) + owed[i + k]!, -1), 2))
    const got = palette[nearestColor(palette, [numberFor(wanted[0]!), numberFor(wanted[1]!), numberFor(wanted[2]!)])]!
    for (const [dx, dy, part] of [
      [1, 0, 7],
      [-1, 1, 3],
      [0, 1, 5],
      [1, 1, 1],
    ] as const) {
      if (x + dx < 0 || x + dx >= old.width || y + dy >= old.height) continue
      for (const k of [0, 1, 2] as const)
        owed[i + 3 * (dy * old.width + dx) + k]! += ((wanted[k]! - amount(got[k])) * part) / 16
    }
    return got
  })
}
/** One round: each pixel goes to its nearest colour, and each colour moves to the middle of its pixels. */
export function moved(pixels: readonly Rgb[], palette: readonly Rgb[]): Rgb[] {
  const sums = palette.map(() => [0, 0, 0, 0])
  for (const color of pixels) {
    const sum = sums[nearestColor(palette, color)]!
    color.forEach((n, k) => (sum[k]! += n))
    sum[3]! += 1
  }
  return sums.map(([r, g, b, count], i) => (count ? [r! / count, g! / count, b! / count] : palette[i]!))
}

/** Each pixel gets `wanted` if one of the nine around it has it (as in gfx's blobs.zig). Past the edge it's off. */
function around(on: readonly boolean[], width: number, wanted: boolean) {
  const height = on.length / width
  return on.map((_, i) => {
    const [x, y] = [i % width, Math.floor(i / width)]
    for (const dy of [-1, 0, 1])
      for (const dx of [-1, 0, 1]) {
        const outside = x + dx < 0 || x + dx >= width || y + dy < 0 || y + dy >= height
        if ((outside ? false : on[i + dy * width + dx]) === wanted) return wanted
      }
    return !wanted
  })
}
export const grow = (on: readonly boolean[], width: number) => around(on, width, true)
export const shrink = (on: readonly boolean[], width: number) => around(on, width, false)
/** The pixels of each blob, from the top down. */
export function blobs(on: readonly boolean[], width: number) {
  const seen = on.map(() => false)
  const found: number[][] = []
  on.forEach((is, start) => {
    if (!is || seen[start]) return
    const pixels = [start]
    seen[start] = true
    for (const i of pixels) {
      const x = i % width
      for (const near of [x > 0 ? i - 1 : -1, x + 1 < width ? i + 1 : -1, i - width, i + width]) {
        if (!on[near] || seen[near]) continue
        seen[near] = true
        pixels.push(near)
      }
    }
    found.push(pixels)
  })
  return found
}

/** The light of red, green and blue, each in a plane of its own, and back. */
export const planes = ({ width, height, data }: Photo) =>
  [0, 1, 2].map((k): Plane => ({ width, height, values: data.filter((_, i) => i % 3 === k).map(amount) }))
export const together = (three: Plane[]) =>
  make(three[0]!.width, three[0]!.height, (x, y): Rgb => {
    const [r, g, b] = three.map(({ width, values }) => numberFor(values[y * width + x]!))
    return [r!, g!, b!]
  })

/** The photo as an address for an `<img class="pixels">`: a BMP file, which needs nothing but a few numbers in front of the pixels. */
export function address({ width, height, data }: Photo) {
  const row = Math.ceil((3 * width) / 4) * 4
  const bytes = new Uint8Array(54 + row * height)
  const view = new DataView(bytes.buffer)
  bytes.set([0x42, 0x4d])
  view.setUint32(2, bytes.length, true)
  view.setUint32(10, 54, true)
  view.setUint32(14, 40, true)
  view.setInt32(18, width, true)
  view.setInt32(22, -height, true) // from the top down
  view.setUint16(26, 1, true)
  view.setUint16(28, 24, true)
  for (let y = 0; y < height; y++)
    for (let x = 0; x < width; x++)
      for (let k = 0; k < 3; k++) bytes[54 + y * row + 3 * x + 2 - k] = data[3 * (y * width + x) + k]!
  let text = ''
  for (const byte of bytes) text += String.fromCharCode(byte)
  return `data:image/bmp;base64,${btoa(text)}`
}
