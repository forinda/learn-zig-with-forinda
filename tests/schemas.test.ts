// The frontmatter rules the build enforces (src/schemas.ts). The build only checks rules a real page exercises, so
// a rule for a section with no pages yet would ship unverified; these call the schemas directly.
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { schemas } from '../src/schemas.ts'

/** The problems a schema finds in a page's frontmatter, as "key: message". */
function problems(glob: keyof typeof schemas, data: Record<string, unknown>): string[] {
  const result = schemas[glob]['~standard'].validate(data)
  if (result instanceof Promise) throw new Error('a schema should validate synchronously')
  return (result.issues ?? []).map((i) => `${i.path?.join('.')}: ${i.message}`)
}

/** A contests lesson that breaks no rules; each test below changes one thing. */
const page = {
  title: 'Union by size',
  description: 'Joining two groups by hanging the smaller one under the larger, and why that alone bounds the depth.',
  group: 'Disjoint sets',
  order: 2,
  step: '12-union-by-size',
  level: 'standard',
}

test('a contests page passes when every rule is met', () => {
  assert.deepEqual(problems('contests/**/*.md', page), [])
})

test('a contests page states its level, and only one of the three', () => {
  for (const level of ['warm-up', 'standard', 'hard']) {
    assert.deepEqual(problems('contests/**/*.md', { ...page, level }), [], level)
  }
  assert.deepEqual(problems('contests/**/*.md', { ...page, level: 'medium' }), [
    'level: Expected one of: warm-up, standard, hard',
  ])
  assert.deepEqual(problems('contests/**/*.md', { ...page, level: undefined }), [
    'level: Expected one of: warm-up, standard, hard',
  ])
})

test('a contests page belongs to one of the ten stages and names its step', () => {
  assert.deepEqual(problems('contests/**/*.md', { ...page, group: 'Disjoint set' }).length, 1)
  assert.deepEqual(problems('contests/**/*.md', { ...page, step: 'union-by-size' }), [
    'step: Expected a step folder name like 01-hello',
  ])
})

test('a practice page carries no group, so the theme does not look for a lesson that pairs with it', () => {
  const practice = { title: 'Practice: disjoint sets', description: 'More problems on disjoint sets.', sidebar: 'false' }
  assert.deepEqual(problems('contests/**/practice.md', practice), [])
  assert.deepEqual(problems('contests/**/practice.md', { ...practice, sidebar: undefined }).length, 1)
})
