// The last word on every page's <head>. clarusjs calls `transformHead` after it has built the title, the social tags
// and any site-wide JSON-LD, so this is where things that depend on the route go.
import { breadcrumbs as trail } from 'clarusjs/seo'
import { sections } from './groups.ts'
// When each page was first written and last changed, read out of git by scripts/page-dates.ts. A page the file
// does not know, because it is new or because the checkout was shallow, simply says nothing about its dates.
import pageDates from './page-dates.json' with { type: 'json' }

/** What clarusjs hands the transform: the route it is serving, and the source file it came from. */
type Page = { route: string; path: string }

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

/** Everything the site is about, named once so every page says the same thing. */
const zig = { '@type': 'ComputerLanguage', name: 'Zig' }
const publisher = { '@type': 'Organization', name: site_name, url: site + '/' }
/** The content licence, as LICENSE-CONTENT and the footer of every page already say. */
const licence = 'https://creativecommons.org/licenses/by-sa/4.0/'

/**
 * JSON-LD, escaped for a `<script>`: a `<` or a lone line separator inside a string would otherwise end the tag or
 * break the parse. The same characters @clarusjs/content escapes when it emits a page's own `jsonLd`.
 */
function json(data: unknown) {
  return JSON.stringify(data).replace(/[<>&\u2028\u2029]/g, (c) => `\\u${c.charCodeAt(0).toString(16).padStart(4, '0')}`)
}

/** `&#39;` and friends back into characters: the head holds them escaped, and JSON-LD wants the text itself. */
function decode(text: string) {
  return text
    .replace(/&#(\d+);/g, (_, n: string) => String.fromCharCode(Number(n)))
    .replace(/&quot;/g, '"')
    .replace(/&apos;/g, "'")
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&amp;/g, '&')
}

const titleOf = (head: string) => decode(/<title\b[^>]*>([\s\S]*?)<\/title\s*>/i.exec(head)?.[1] ?? '').split(' · ')[0] ?? ''
const descriptionOf = (head: string) =>
  decode(/<meta\b[^>]*\bname="description"[^>]*\bcontent="([^"]*)"/i.exec(head)?.[1] ?? '')

/**
 * What each page is, in the words a search engine and an answer engine both read.
 *
 * The site-wide WebSite and Organization are set in vite.config.ts and say what the site is; this says what the
 * page is. Every one of them is tied to Zig through `about`, because "a worked example of X in Zig" is the thing
 * someone is looking for when they arrive, and nothing in the HTML said so.
 *
 * Nothing here is written into a page's frontmatter: the title and description are already there, and copying them
 * into 400 more blocks would only give them somewhere to drift apart.
 */
function structured(head: string, route: string) {
  const parts = route.split('/').filter(Boolean)
  const section = parts[0] ?? ''
  // The home page carries the site-wide pair, and /zig writes its own CollectionPage in its frontmatter.
  if (!parts.length || route.replace(/\/+$/, '') === '/zig') return head
  const known = section in endings || section === 'start'
  if (!known) return head

  const name = titleOf(head)
  const description = descriptionOf(head)
  if (!name) return head

  const when: { datePublished?: string; dateModified?: string } =
    (pageDates as Record<string, { datePublished: string; dateModified: string }>)[
      route.replace(/\/+$/, '') || '/'
    ] ?? {}

  const common = {
    '@context': 'https://schema.org',
    '@type': '',
    name,
    description: description || undefined,
    url: site + route,
    datePublished: when.datePublished,
    dateModified: when.dateModified,
    inLanguage: 'en',
    isAccessibleForFree: true,
    about: zig,
    isPartOf: { '@type': 'WebSite', name: site_name, url: site + '/' },
    publisher,
  }

  // A track's own page lists what is in the track; it teaches nothing itself.
  if (parts.length === 1)
    return head + `<script type="application/ld+json">${json({ ...common, '@type': 'CollectionPage' })}</script>`

  // A lesson checks that a page was understood: quizzes, a snippet to predict, an error to fix, a step to build.
  const data =
    section === 'learn'
      ? { ...common, '@type': 'LearningResource', learningResourceType: 'Quiz', teaches: zig, license: licence }
      : {
          ...common,
          '@type': 'TechArticle',
          headline: name,
          // Every example on the site was run with this, and saying which version is most of what dates a Zig page.
          // `proficiencyLevel` is deliberately absent: it cannot be worked out from the route, and the pages run
          // from "install Zig" to training a transformer, so one value for all of them would be a false claim.
          dependencies: 'Zig 0.17.0',
          author: { '@type': 'Person', name: 'Felix Orinda' },
          license: licence,
        }
  return head + `<script type="application/ld+json">${json(data)}</script>`
}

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
  // `structured` reads the title before `describe` appends the section to it, so the name it publishes is the
  // page's own rather than the one the browser tab shows.
  const said = structured(head, page.route)
  return breadcrumbs(describe(said, page.route), page.route)
}
