// The last word on every page's <head>. clarusjs calls `transformHead` after it has built the title, the social tags
// and any site-wide JSON-LD, so this is where things that depend on the route go.
import { breadcrumbs as trail } from 'clarusjs/seo'
import { sections } from './groups.ts'

type Page = { route: string }

/** The site's own address, as vite.config.ts sets it. */
const site = 'https://tutme.forinda.org'

/**
 * What each section's titles end with. A page's own title is short because it is also its label in the sidebar, so the
 * words someone would actually search for go here: "A tiny GPT · AI from scratch in Zig" rather than the site's name
 * on all 385 pages. The Course's lessons check the understanding of a page that teaches the same thing and carry the
 * same title, so they say which of the two they are: left alone, 191 pairs go to a search engine under one name.
 */
const endings: Record<string, string> = {
  ai: 'AI from scratch in Zig',
  maths: 'Maths for graphics in Zig',
  projects: 'Zig projects from scratch',
  guide: 'Learn Zig from scratch',
  learn: 'Tutme',
}

const site_name = 'Tutme'

function describe(head: string, route: string) {
  const section = route.split('/').filter(Boolean)[0] ?? ''
  const ending = endings[section]
  if (!ending) return head
  // A track's own page (/guide, /projects, /maths, /ai, /learn): one segment, and already titled for its track.
  const isTrack = route.replace(/\/+$/, '').split('/').filter(Boolean).length === 1
  const mark = (text: string) => {
    const own = text.endsWith(' · ' + site_name) ? text.slice(0, -(site_name.length + 3)) : text
    // Appending the ending to "AI from scratch in Zig" gave it twice over, and the Course's own page lists the
    // lessons rather than being one, so it is not "check yourself" either.
    if (isTrack) return own === ending ? own : own + ' · ' + site_name
    const said = section === 'learn' && !own.endsWith(': check yourself') ? own + ': check yourself' : own
    return said + ' · ' + ending
  }
  return head
    .replace(/(<title\b[^>]*>)([\s\S]*?)(<\/title\s*>)/i, (_, a, text: string, b) => a + mark(text) + b)
    .replace(
      /(<meta\b[^>]*\bproperty="og:title"[^>]*\bcontent=")([^"]*)(")/gi,
      (_, a: string, text: string, b: string) => a + mark(text) + b,
    )
}

/** The trail a search result shows instead of the bare address: the site, the section, and the page. */
function breadcrumbs(head: string, route: string) {
  const parts = route.split('/').filter(Boolean)
  if (parts.length < 2) return head
  const section = sections[parts[0] as keyof typeof sections]
  if (!section) return head
  const title = /<title\b[^>]*>([\s\S]*?)<\/title\s*>/i.exec(head)?.[1]?.split(' · ')[0]
  if (!title) return head
  const data = trail([
    { name: 'Tutme', url: site },
    { name: section, url: `${site}/${parts[0]}` },
    { name: title, url: site + route },
  ])
  return head + `<script type="application/ld+json">${JSON.stringify(data).replace(/</g, '\\u003c')}</script>`
}

export function transformHead(head: string, page: Page) {
  if (page.route === '/404' || page.route === '/500') return head
  return breadcrumbs(describe(head, page.route), page.route)
}
