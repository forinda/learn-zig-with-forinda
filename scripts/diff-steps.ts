// Differences between lesson steps. `diffStep` is a patch (paths like src/main.zig) that `scripts/carry.ts` can apply;
// `displayDiff` is the same without the `// #region` marker lines, for the collapsed "what changed" section at the end
// of a guide page (code/diffs/NN-slug.diff, a project's in code/projects/<name>/diffs/; written by `pnpm diffs`,
// checked in CI with `--check`).
// `node scripts/diff-steps.ts <from> <to>` prints the patch between two steps.
import { spawnSync } from 'node:child_process'
import { cpSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { basename, join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'
import { listSteps, STEPS, stepRoots } from './check-steps.ts'

export const DIFFS = fileURLToPath(new URL('../code/diffs/', import.meta.url))

const FILES = ['build.zig', 'build.zig.zon', 'src', 'courses', 'tools', 'packages', 'riders', 'guest', 'README.md', '.github']

/** The diff from step folder `prev` to its sibling `cur`, with paths as the reader sees them (src/main.zig).
 * Only files git would keep are compared (never a local .zig-cache or zig-pkg): each step's kept files are copied into
 * a scratch folder first, and git diffs the copies, so moved files still show as renames. */
export function diffStep(prev: string, cur: string): string {
  const [a, b] = [basename(prev), basename(cur)]
  const scratch = mkdtempSync(join(tmpdir(), 'diff-steps-'))
  try {
    for (const [from, name] of [[prev, a], [cur, b]]) {
      for (const f of FILES) {
        if (!existsSync(join(from, f))) continue
        for (const rel of filesUnder(join(from, f))) cpSync(join(from, f) + rel, join(scratch, name, f) + rel)
      }
    }
    let out = ''
    for (const f of FILES) {
      const [inPrev, inCur] = [existsSync(join(scratch, a, f)), existsSync(join(scratch, b, f))]
      if (!inPrev && !inCur) continue
      // A folder on one side only: an empty one on the other, so its files show as added or removed.
      const isDir = statSync(join(scratch, inPrev ? a : b, f)).isDirectory()
      if (isDir) for (const name of [a, b]) mkdirSync(join(scratch, name, f), { recursive: true })
      const x = isDir || inPrev ? `${a}/${f}` : '/dev/null'
      const y = isDir || inCur ? `${b}/${f}` : '/dev/null'
      // exit 1 means "they differ"; anything else is an error
      const r = spawnSync('git', ['diff', '--no-index', '--no-prefix', '--', x, y], { cwd: scratch, encoding: 'utf8' })
      if (r.status !== 0 && r.status !== 1) throw new Error(`git diff ${x} ${y}: ${r.stderr}`)
      out += r.stdout
    }
    // plain paths, and no `index <hash>..<hash>` lines: not needed to apply the patch
    return out.replaceAll(`${a}/`, '').replaceAll(`${b}/`, '').replace(/^index [0-9a-f]+\.\.[0-9a-f]+.*\n/gm, '')
  } finally {
    rmSync(scratch, { recursive: true, force: true })
  }
}

/** Files under `path` (itself, if it's a file), as suffixes of it: '' or '/name', sorted. Inside a git repository,
 * only files git would keep (tracked, or new and not ignored); outside one (the scripts' own tests), every file. */
function filesUnder(path: string): string[] {
  if (!statSync(path).isDirectory()) return ['']
  const r = spawnSync('git', ['ls-files', '--cached', '--others', '--exclude-standard', '-z', '--', '.'], { cwd: path, encoding: 'utf8' })
  if (r.status === 0) return r.stdout.split('\0').filter(Boolean).map((f) => '/' + f).sort()
  return readdirSync(path, { recursive: true, withFileTypes: true })
    .filter((e) => e.isFile())
    .map((e) => '/' + relative(path, join(e.parentPath, e.name)).replaceAll('\\', '/'))
    .sort()
}

/** `diffStep` without the region marker lines: what a reader compares. */
export function displayDiff(prev: string, cur: string): string {
  return diffStep(prev, cur).replace(/^[ +-][ \t]*\/\/ #(end)?region\b.*\n/gm, '')
}

/** Writes every step's display diff (each step after the first); returns the file names written. */
export function writeDiffs(steps: string, diffs: string | undefined): string[] {
  if (!diffs) return []
  mkdirSync(diffs, { recursive: true })
  const names = listSteps(steps)
  return names.slice(1).map((name, i) => {
    writeFileSync(join(diffs, `${name}.diff`), displayDiff(join(steps, names[i]!), join(steps, name)))
    return `${name}.diff`
  })
}

/** The display diffs that are missing or differ from what the steps give now. A track that keeps no diffs has none
 * to be stale. */
export function staleDiffs(steps: string, diffs: string | undefined): string[] {
  if (!diffs) return []
  const names = listSteps(steps)
  return names.slice(1).flatMap((name, i) => {
    const file = join(diffs, `${name}.diff`)
    const want = displayDiff(join(steps, names[i]!), join(steps, name))
    return existsSync(file) && readFileSync(file, 'utf8') === want ? [] : [`${name}.diff`]
  })
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const args = process.argv.slice(2)
  const shown = (root: { diffs?: string }, f: string) => relative(join(STEPS, '..', '..'), join(root.diffs!, f))
  if (args[0] === '--check') {
    let stale = 0
    for (const root of stepRoots()) {
      for (const f of staleDiffs(root.steps, root.diffs)) {
        console.error(`stale: ${shown(root, f)} (run pnpm diffs)`)
        stale++
      }
    }
    if (stale) process.exit(1)
  } else if (args.length === 2) {
    process.stdout.write(diffStep(join(STEPS, args[0]!), join(STEPS, args[1]!)))
  } else if (args.length === 0) {
    for (const root of stepRoots()) for (const f of writeDiffs(root.steps, root.diffs)) console.log(`wrote ${shown(root, f)}`)
  } else {
    console.error('usage: node scripts/diff-steps.ts [--check | <fromStep> <toStep>]')
    process.exit(2)
  }
}
