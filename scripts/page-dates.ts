/**
 * When each page was first written and last changed, from git, for the `datePublished` and `dateModified` a search
 * engine reads out of a page's JSON-LD.
 *
 * One pass over the whole history rather than a `git log` for each of four hundred pages: the dates are read from
 * the commits themselves, so they cannot drift from what the repository says. Renames are not followed, so a page
 * that was moved counts as first written when it arrived at its current path. Saying that here is cheaper than
 * following renames for a handful of pages nobody is dating to the day.
 *
 * Run by `pnpm dates`, and by `pnpm build` before the site is built. The build needs the full history to do this:
 * a shallow checkout leaves the dates it cannot see out of the file, and a page without them simply says nothing
 * about when it was written, which is better than saying something untrue.
 */
import { execFileSync } from 'node:child_process'
import { writeFileSync } from 'node:fs'
import { join } from 'node:path'

const root = join(import.meta.dirname, '..')
const out = join(root, 'src', 'page-dates.json')

/** `<author date>\n<path>\n<path>…`, newest commit first, one blank line between commits. */
const log = execFileSync('git', ['log', '--date-order', '--pretty=format:%x00%aI', '--name-only', '--', 'src/pages'], {
  cwd: root,
  encoding: 'utf8',
  maxBuffer: 256 * 1024 * 1024,
})

const dates: Record<string, { first: string; last: string }> = {}
for (const commit of log.split('\u0000')) {
  const lines = commit.split('\n').filter(Boolean)
  const when = lines.shift()
  if (!when) continue
  for (const path of lines) {
    if (!path.startsWith('src/pages/') || !path.endsWith('.md')) continue
    // Newest first, so the first time a path is seen is its last change, and every later sighting is earlier.
    const seen = dates[path]
    if (seen) seen.first = when
    else dates[path] = { first: when, last: when }
  }
}

/** `src/pages/ai/x/01-y.md` is served at `/ai/x/01-y`, and an `index.md` at its folder. */
const routes: Record<string, { datePublished: string; dateModified: string }> = {}
for (const [path, when] of Object.entries(dates)) {
  const route = '/' + path.slice('src/pages/'.length).replace(/\.md$/, '').replace(/(^|\/)index$/, '')
  routes[route === '' ? '/' : route] = { datePublished: when.first, dateModified: when.last }
}

const sorted = Object.fromEntries(Object.entries(routes).sort(([a], [b]) => a.localeCompare(b)))
writeFileSync(out, JSON.stringify(sorted, null, 2) + '\n')
console.log(`wrote ${Object.keys(sorted).length} page dates to src/page-dates.json`)
