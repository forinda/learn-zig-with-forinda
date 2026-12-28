/**
 * When each page was first written and last changed, from git, for the `datePublished` and `dateModified` a search
 * engine reads out of a page's JSON-LD.
 *
 * One pass over the whole history rather than a `git log` for each of four hundred pages: the dates are read from
 * the commits themselves, so they cannot drift from what the repository says. Renames are not followed, so a page
 * that was moved counts as first written when it arrived at its current path. Saying that here is cheaper than
 * following renames for a handful of pages nobody is dating to the day.
 *
 * Run by `pnpm dates`, and by `pnpm build` before the site is built. The build needs the full history to do this.
 * A shallow clone does not have it and does not say so in the log: git treats the shallow boundary as the first
 * commit, so every page looks as though it arrived there, and the file would claim one date for all four hundred
 * of them. So a shallow clone is detected and the file written empty, and a page without dates simply says nothing
 * about when it was written, which is better than saying something untrue.
 */
import { execFileSync } from 'node:child_process'
import { writeFileSync } from 'node:fs'
import { join } from 'node:path'

const root = join(import.meta.dirname, '..')
const out = join(root, 'src', 'page-dates.json')

const git = (...args: string[]) =>
  execFileSync('git', args, { cwd: root, encoding: 'utf8', maxBuffer: 256 * 1024 * 1024 }).trim()

if (git('rev-parse', '--is-shallow-repository') === 'true') {
  writeFileSync(out, '{}\n')
  console.log('shallow clone: no page dates written, so no page claims one it cannot show')
  process.exit(0)
}

/** `<author date>\n<path>\n<path>…`, one commit per NUL. */
const log = git('log', '--pretty=format:%x00%aI', '--name-only', '--', 'src/pages')

/**
 * The earliest and latest commit each page appears in. Taken as the smallest and largest rather than the first and
 * last seen: an author date is whatever the commit says it is, and a commit written later can carry an earlier one,
 * which gave a page a modification date before its publication date.
 */
const dates: Record<string, { first: number; last: number }> = {}
for (const commit of log.split('\u0000')) {
  const lines = commit.split('\n').filter(Boolean)
  const when = lines.shift()
  if (!when) continue
  const at = Date.parse(when)
  if (Number.isNaN(at)) continue
  for (const path of lines) {
    if (!path.startsWith('src/pages/') || !path.endsWith('.md')) continue
    const seen = dates[path]
    if (seen) {
      seen.first = Math.min(seen.first, at)
      seen.last = Math.max(seen.last, at)
    } else dates[path] = { first: at, last: at }
  }
}

/** `src/pages/ai/x/01-y.md` is served at `/ai/x/01-y`, and an `index.md` at its folder. */
const routes: Record<string, { datePublished: string; dateModified: string }> = {}
for (const [path, when] of Object.entries(dates)) {
  const route = '/' + path.slice('src/pages/'.length).replace(/\.md$/, '').replace(/(^|\/)index$/, '')
  routes[route === '' ? '/' : route] = {
    datePublished: new Date(when.first).toISOString(),
    dateModified: new Date(when.last).toISOString(),
  }
}

const sorted = Object.fromEntries(Object.entries(routes).sort(([a], [b]) => a.localeCompare(b)))
writeFileSync(out, JSON.stringify(sorted, null, 2) + '\n')
console.log(`wrote ${Object.keys(sorted).length} page dates to src/page-dates.json`)
