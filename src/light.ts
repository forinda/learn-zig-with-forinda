/** How much light a part of 255 gives, from 0 to 1, and back (as in gfx's light.zig). */
export const amount = (part: number) => (part <= 0.04045 ? part / 12.92 : ((part + 0.055) / 1.055) ** 2.4)
export const partFor = (light: number) => (light <= 0.0031308 ? light * 12.92 : 1.055 * light ** (1 / 2.4) - 0.055)
