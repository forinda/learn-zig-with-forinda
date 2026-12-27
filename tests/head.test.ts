// What every page says about itself in its <head>: the title a search result shows, and the JSON-LD under it.
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { transformHead } from '../src/head.ts'

/** A head as clarusjs hands it over: a title, a description, and nothing else that matters here. */
const head = (title: string, description = 'A description.') =>
  `<title>${title}</title><meta name="description" content="${description}">`

/** Every JSON-LD block in a head, parsed. */
function blocks(html: string): Record<string, unknown>[] {
  return [...html.matchAll(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/g)].map(([, json]) =>
    JSON.parse(json!.replace(/\\u003c/g, '<').replace(/\\u003e/g, '>').replace(/\\u0026/g, '&')),
  )
}

const typesOn = (route: string, title = 'Hash maps', description = 'A description.') =>
  blocks(transformHead(head(title, description), { route, path: '' })).map((b) => b['@type'])

test('a teaching page is a TechArticle, tied to Zig and to the version it was run with', () => {
  const [article] = blocks(transformHead(head('Hash maps'), { route: '/guide/memory/20-hash-maps', path: '' }))
  assert.equal(article!['@type'], 'TechArticle')
  assert.equal(article!.name, 'Hash maps')
  assert.equal(article!.url, 'https://tutme.forinda.org/guide/memory/20-hash-maps')
  assert.deepEqual(article!.about, { '@type': 'ComputerLanguage', name: 'Zig' })
  assert.equal(article!.dependencies, 'Zig 0.17.0')
  assert.equal(article!.isAccessibleForFree, true)
})

test('a lesson is a LearningResource, not an article', () => {
  assert.deepEqual(typesOn('/learn/memory/20-hash-maps'), ['LearningResource', 'BreadcrumbList'])
})

test("a track's own page lists what is in it rather than teaching", () => {
  assert.deepEqual(typesOn('/ai'), ['CollectionPage'])
})

test('the name is the page, not the page plus its section', () => {
  // `describe` appends " · AI from scratch in Zig" to the title; the structured name must not pick that up.
  const [article] = blocks(transformHead(head('A tiny GPT'), { route: '/ai/attention/34-a-tiny-gpt', path: '' }))
  assert.equal(article!.name, 'A tiny GPT')
  assert.equal(article!.headline, 'A tiny GPT')
})

test('an escaped description comes back as the text it stands for', () => {
  const [article] = blocks(
    transformHead(head('A C library: SQLite', 'SQLite&#39;s C API &amp; the &quot;step&quot; call'), {
      route: '/guide/c-libraries/52-a-c-library-sqlite',
      path: '',
    }),
  )
  assert.equal(article!.description, `SQLite's C API & the "step" call`)
})

test('a < in a title cannot end the script tag', () => {
  const html = transformHead(head('Comparing with &lt;'), { route: '/guide/basics/04-values-and-types', path: '' })
  const script = /<script type="application\/ld\+json">([\s\S]*?)<\/script>/.exec(html)![1]!
  assert.ok(!script.includes('<'), 'a raw < survived into the script')
  assert.equal(JSON.parse(script.replace(/\\u003c/g, '<')).name, 'Comparing with <')
})

test('the pages that carry their own structured data are left alone', () => {
  // The home page has the site-wide WebSite and Organization; /zig writes its CollectionPage in its frontmatter.
  assert.deepEqual(typesOn('/'), [])
  assert.deepEqual(typesOn('/zig'), [])
  assert.deepEqual(typesOn('/404'), [])
})

test('a page with no title claims nothing', () => {
  assert.deepEqual(blocks(transformHead('<meta name="description" content="x">', { route: '/guide/x/y', path: '' })), [])
})
