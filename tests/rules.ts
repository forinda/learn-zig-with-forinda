// The rules every guide page and lesson follows (tests/pages.test.ts runs them on src/pages and on broken fixtures).
// Guide pages teach (Engage, Explore, Explain, Elaborate); lessons check understanding (Recall, Predict, Fix it,
// Build it, and Stretch at the end of a part).
import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs'
import { basename, dirname, join } from 'node:path'
import { beside, sectionOf, units, type Part } from '../src/course.ts'

export const GAME = 'In the game'
export const PROJECT = 'In the project'
export const LESSON_STEPS = ['Recall', 'Predict', 'Fix it', 'Build it'] as const
export const STRETCH = 'Stretch'
export const MIN_QUIZZES = 3
export const MAX_ZIG_LINES = 15

/**
 * Every .md file under `dir`, as absolute paths, except an `index.md`, a `notes.md` or a `practice.md`: a section's
 * index is a listing of what is in it (/learn lists the 36 courses), a notes page is a retrospective across a whole
 * stage, and a practice page is extra problems at the end of a Contests stage. None is a step or a lesson, so none
 * is counted as one or held to their rules.
 */
export function mdUnder(dir: string): string[] {
  if (!existsSync(dir)) return []
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name)
    if (statSync(path).isDirectory()) return mdUnder(path)
    const skip = name === 'index.md' || name === 'notes.md' || name === 'practice.md'
    return name.endsWith('.md') && !skip ? [path] : []
  })
}

/** A page's frontmatter as plain key -> string (quotes removed). */
export function frontmatter(text: string): Record<string, string> {
  const m = text.match(/^---\n([\s\S]*?)\n---/)
  const out: Record<string, string> = {}
  for (const line of (m?.[1] ?? '').split('\n')) {
    const kv = line.match(/^([a-z]+):\s*(.*)$/)
    if (kv) out[kv[1]!] = kv[2]!.replace(/^"(.*)"$/, '$1')
  }
  return out
}

const body = (text: string) => text.replace(/^---\n[\s\S]*?\n---\n/, '')
/** The body without fenced code (headings inside code samples aren't steps). */
const prose = (text: string) => text.replace(/^(```|~~~)[\s\S]*?^\1/gm, '')
const h2s = (text: string) => [...prose(text).matchAll(/^## (.+)$/gm)].map((m) => m[1]!.trim())
/** The text of one `##` section (up to the next `##`). */
const section = (text: string, title: string) => text.split(new RegExp(`^## ${title}\\s*$`, 'm'))[1]?.split(/^## /m)[0] ?? ''

/** Where a part's or a project's step folders are, relative to the repository: code/steps for the parts,
 * code/projects/<code>/steps for a project, or a stage of maths or AI. */
export function stepsPath(unit: Part | undefined): string {
  const project = Object.values(beside).flat().find((p) => p.slug === unit?.slug)
  return project ? `code/projects/${project.code}/steps` : 'code/steps'
}

/** Problems both kinds of page share: part (or project) and folder, step folder, no long retyped game code. */
function common(file: string, fm: Record<string, string>, text: string, codeDir: string): string[] {
  const problems: string[] = []
  const part = units.find((p) => p.title === fm.group)
  if (!part) problems.push(`group: "${fm.group}" is not a part or a project`)
  else if (basename(dirname(file)) !== part.slug) problems.push(`folder: a "${part.title}" page belongs in ${part.slug}/`)
  const steps = stepsPath(part)
  if (!fm.step || !existsSync(join(codeDir, '..', steps, fm.step))) problems.push(`step: ${steps}/${fm.step} doesn't exist`)
  for (const m of text.matchAll(/^```zig[^\n]*\n([\s\S]*?)^```/gm)) {
    const lines = m[1]!.split('\n').length - 1
    if (lines > MAX_ZIG_LINES) problems.push(`code: a ${lines}-line zig block; game code comes from its step folder (<<< @/${stepsPath(part)}/...)`)
  }
  return problems
}

/** Links in `text` to pages under `/prefix/`, as file paths under `pagesDir` (that may not exist). */
function linkedPages(text: string, prefix: string, pagesDir: string): string[] {
  return [...text.matchAll(new RegExp(`\\]\\((/${prefix}/[^)#\\s]+)`, 'g'))].map((m) => join(pagesDir, `${m[1]}.md`))
}

/** What's wrong with one guide page or project page (empty: nothing). Headings are free (they name the concept); a
 * page must end with an "In the game" section ("In the project" for a project) with code from its own step, and a
 * diff only in the collapsed section at the end. */
export function guideProblems(file: string, codeDir: string, pagesDir: string): string[] {
  const text = readFileSync(file, 'utf8')
  const fm = frontmatter(text)
  const b = body(text)
  const problems = common(file, fm, b, codeDir)
  const part = units.find((p) => p.title === fm.group)
  const last = sectionOf(part?.slug) === 'guide' ? GAME : PROJECT
  const steps = stepsPath(part)
  const h = h2s(b)
  if (!h.includes(last)) problems.push(`game: no "## ${last}" section`)
  else if (fm.step && !section(b, last).includes(`<<< @/${steps}/${fm.step}/`)) problems.push(`game: "${last}" includes no code from ${steps}/${fm.step}/`)
  if (h.length && h.at(-1) !== last) problems.push(`game: "${last}" must be the last section (it was "${h.at(-1)}")`)
  for (const m of b.matchAll(/<<< @\/code\/diffs\//g)) {
    const before = b.slice(0, m.index)
    if (before.lastIndexOf('<details>') < before.lastIndexOf('</details>') || before.lastIndexOf('<details>') === -1) problems.push('code: a diff outside the collapsed <details> section')
  }
  const lessons = linkedPages(b, 'learn', pagesDir)
  const own = `/learn/${basename(dirname(file))}/${basename(file, '.md')}`
  if (!lessons.length) problems.push('lesson: no link to its lesson (/learn/...)')
  else if (lessons.at(-1) !== join(pagesDir, `${own}.md`)) problems.push(`lesson: links to ${lessons.at(-1)!.slice(pagesDir.length - 1, -3)}, expected its own lesson ${own}`)
  else if (!existsSync(lessons.at(-1)!)) problems.push(`lesson: ${own} doesn't exist`)
  return problems
}

/** What's wrong with one lesson (empty: nothing). */
export function lessonProblems(file: string, codeDir: string, pagesDir: string): string[] {
  const text = readFileSync(file, 'utf8')
  const fm = frontmatter(text)
  const b = body(text)
  const problems = common(file, fm, b, codeDir)
  const h = h2s(b)
  const want = [...LESSON_STEPS].join('|')
  if (h.join('|') !== want && h.join('|') !== `${want}|${STRETCH}`) problems.push(`steps: [${h.join(', ')}], expected [${LESSON_STEPS.join(', ')}] (+ ${STRETCH})`)
  const quizzes = (b.match(/^:::+ *quiz\b/gm) ?? []).length
  if (quizzes < MIN_QUIZZES) problems.push(`quiz: ${quizzes} quizzes, at least ${MIN_QUIZZES}`)
  for (const s of ['Predict', 'Fix it']) if (!/^:::+ *quiz\b/m.test(section(b, s))) problems.push(`${s}: no ::: quiz`)
  const build = section(b, 'Build it')
  if (!/zig build test/.test(build)) problems.push('Build it: no zig build test')
  if (!/^### Exercise/m.test(build)) problems.push('Build it: no ### Exercise')
  const unit = units.find((p) => p.title === fm.group)
  const teaching = sectionOf(unit?.slug)
  const guides = linkedPages(b.split(/^## /m)[0] ?? '', teaching, pagesDir)
  const own = `/${teaching}/${basename(dirname(file))}/${basename(file, '.md')}`
  if (!guides.length) problems.push(`guide: no "read first" link to its page (/${teaching}/...) before the first step`)
  else if (guides[0] !== join(pagesDir, `${own}.md`)) problems.push(`guide: links to ${guides[0]!.slice(pagesDir.length - 1, -3)}, expected its own guide page ${own}`)
  else if (!existsSync(guides[0]!)) problems.push(`guide: ${own} doesn't exist`)
  const part = unit
  if (part && !part.competencies.includes(fm.competency ?? '')) problems.push(`competency: "${fm.competency}" isn't listed for ${part.title} in src/course.ts`)
  return problems
}

/** Every guide (or project) page has a lesson at the same path under learn/, and every lesson a page. */
export function pairProblems(pagesDir: string): string[] {
  const rel = (section: string) => mdUnder(join(pagesDir, section)).map((f) => f.slice(join(pagesDir, section).length))
  const teaching = new Map(
    (['guide', 'projects', 'maths', 'ai', 'contests'] as const).flatMap((s) => rel(s).map((f) => [f, s] as const)),
  )
  const learn = new Set(rel('learn'))
  return [
    ...[...teaching].filter(([f]) => !learn.has(f)).map(([f, s]) => `pair: ${s}${f} has no lesson learn${f}`),
    ...[...learn]
      .filter((f) => !teaching.has(f))
      .map((f) => `pair: learn${f} has no guide, project, maths, AI or contests page`),
  ]
}

/** Pages of each part ordered 1..n with no gaps or repeats. */
export function orderProblems(files: string[]): string[] {
  const byPart = new Map<string, number[]>()
  for (const f of files) {
    const fm = frontmatter(readFileSync(f, 'utf8'))
    byPart.set(fm.group ?? '', [...(byPart.get(fm.group ?? '') ?? []), Number(fm.order)])
  }
  return [...byPart].flatMap(([group, orders]) => {
    const sorted = [...orders].sort((a, b) => a - b)
    return sorted.every((o, i) => o === i + 1) ? [] : [`order: ${group} is ordered [${sorted.join(', ')}], expected 1..${sorted.length}`]
  })
}

/** Each part's last lesson ends with a Stretch step (the part's create task); no other lesson has one. */
export function stretchProblems(files: string[]): string[] {
  const byPart = new Map<string, { order: number; file: string }[]>()
  for (const f of files) {
    const fm = frontmatter(readFileSync(f, 'utf8'))
    byPart.set(fm.group ?? '', [...(byPart.get(fm.group ?? '') ?? []), { order: Number(fm.order), file: f }])
  }
  return [...byPart].flatMap(([group, list]) => {
    const last = Math.max(...list.map((l) => l.order))
    return list.flatMap(({ order, file }) => {
      const has = h2s(body(readFileSync(file, 'utf8'))).includes(STRETCH)
      if (order === last && !has) return [`stretch: ${group}'s last lesson (${basename(file)}) has no ## ${STRETCH}`]
      if (order !== last && has) return [`stretch: ${basename(file)} isn't ${group}'s last lesson but has ## ${STRETCH}`]
      return []
    })
  })
}
