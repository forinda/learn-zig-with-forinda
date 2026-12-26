import { amount, partFor } from '~/light.ts'

/** Red, green and blue, from 0 to 255. */
export type Color = readonly [number, number, number]

const each = (a: Color, b: Color, how: (a: number, b: number) => number): Color => {
  const one = (i: 0 | 1 | 2) => Math.round(partFor(how(amount(a[i] / 255), amount(b[i] / 255))) * 255)
  return [one(0), one(1), one(2)]
}

/** `top` over `under`, in light: at 0 it hides nothing, and at 1 everything (as in gfx's blend.zig). */
export const over = (top: Color, cover: number, under: Color) => each(top, under, (a, b) => a * cover + b * (1 - cover))

/** `color` in the light of `lamp`. */
export const tint = (color: Color, lamp: Color) => each(color, lamp, (a, b) => a * b)

export const hex = (color: Color) => '#' + color.map((light) => light.toString(16).padStart(2, '0')).join('')
