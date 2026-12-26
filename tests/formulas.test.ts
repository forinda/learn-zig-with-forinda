// Every formula in the pages compiles. markdown-it-texmath prints a broken one as text and the build goes on.
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import temml from 'temml'
import { mdUnder } from './rules.ts'

const PAGES = fileURLToPath(new URL('../src/pages/', import.meta.url))

/** The formulas in a page: $$…$$ blocks, and $…$ in a line, outside code. */
export function formulas(text: string): string[] {
  const prose = text.replace(/^(```|~~~)[\s\S]*?^\1/gm, '').replace(/`[^`\n]*`/g, '')
  const blocks = [...prose.matchAll(/^\$\$\n([\s\S]*?)\n\$\$$/gm)].map((m) => m[1]!)
  const inline = [...prose.replace(/^\$\$\n[\s\S]*?\n\$\$$/gm, '').matchAll(/\$([^\s$](?:[^$\n]*[^\s$])?)\$/g)].map((m) => m[1]!)
  return [...blocks, ...inline]
}

test('every formula in the maths and AI pages compiles', () => {
  let count = 0
  for (const file of [...mdUnder(`${PAGES}maths`), ...mdUnder(`${PAGES}ai`)]) {
    for (const tex of formulas(readFileSync(file, 'utf8'))) {
      assert.doesNotThrow(() => temml.renderToString(tex, { throwOnError: true }), `${file}: ${tex}`)
      count++
    }
  }
  assert.ok(count > 0, 'found no formulas')
})

test('a broken formula is found', () => {
  assert.deepEqual(formulas('a $x^2$ b `$no$`\n\n$$\n\\frac{1}{2}\n$$\n'), ['\\frac{1}{2}', 'x^2'])
  assert.throws(() => temml.renderToString('\\frac{1', { throwOnError: true }))
})
