# Section identity and track framing Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give Projects, Maths and AI their own accent colour through the `data-section` attribute already on every page, and open each of the five hub pages with one paragraph saying what that track is, without dropping below any contrast ratio the stylesheet promises.

**Architecture:** A guard first, then the change it guards. `src/contrast.ts` turns OKLCH into a WCAG ratio; `tests/contrast.test.ts` reads the tokens out of `src/styles/docs.css` and asserts every promised pair, so the section accents added next cannot quietly break one. The accents are token overrides under `[data-section="..."]` - no component, no markup, no page change. The framing paragraphs are five existing Markdown files.

**Tech Stack:** TypeScript, `node --test`, plain CSS custom properties, clarusjs/theme-docs.

**Spec:** `docs/superpowers/specs/2026-12-29-section-identity-design.md`

## Global Constraints

- WCAG 2.2 AA: 4.5:1 for text. Every pair listed in the header of `src/styles/docs.css` keeps its promise, light and dark.
- Only `--accent` and `--accent-soft` vary by section. `--brand`, the neutrals and the status colours are shared and untouched.
- Guide and Course keep today's cobalt: `oklch(0.5 0.19 262)` light, `oklch(0.78 0.12 262)` dark.
- No new page type and no new component. B edits five files that already exist.
- Cycling vocabulary is not removed from any page.
- Never run Prettier on `src/pages/**`.

## Review Focus

1. **Dark mode overridden as well as light.** A section that sets only the light accent shows teal by day and cobalt by night. Task 2's test asserts both for every section.
2. **`--accent` on `--accent-soft` is the thin pair.** Cobalt has 5.21 light; green is 4.69 and teal 4.65. A later nudge to either crosses 4.5 before anything else does. Task 1's test covers this pair by name.
3. **The home page has no `data-section`.** It must keep cobalt, and `src/styles/home.css` reads `var(--accent)` ten times. Task 2's test asserts no section rule matches a page without the attribute.
4. **theme-docs reads `--accent` for its own sidebar and header states.** A section accent will reach them. Task 2 checks a page from each section in the browser and records what it tints.
5. **View transitions are on** (`viewTransitions: true` in `src/nav.ts`). Moving from a Maths page to an AI page changes `--accent` mid-transition. Task 2 checks the move in the browser for a flash.

---

### Task 1: The contrast guard

**Files:**
- Create: `src/contrast.ts`
- Create: `tests/contrast.test.ts`

**Interfaces:**
- Produces: `oklch(l: number, c: number, h: number): Rgb`, `relativeLuminance(colour: Rgb): number`, `contrast(a: Rgb, b: Rgb): number`, and `tokens(css: string, mode: 'light' | 'dark'): Map<string, Rgb>` which reads `--name: oklch(l c h)` declarations out of a stylesheet's text.

- [ ] **Step 1: Write the failing test**

In `tests/contrast.test.ts`, against `src/styles/docs.css` read from disk:

```ts
test('a known colour converts and compares as the stylesheet says it does', () => {
  // --accent on --bg, light. The header rounds this to 6.0; the computed value is 5.97, and the header is not
  // wrong - do not "correct" either to match the other.
  assert.ok(Math.abs(contrast(oklch(0.5, 0.19, 262), oklch(0.985, 0.005, 265)) - 5.97) < 0.05)
})

test('every pair the stylesheet promises still holds, light and dark', () => {
  // for each mode, for each pair below, assert ratio >= 4.5 and report the pair's name when it does not
  // --fg on --bg, --fg on --surface, --muted on --bg, --muted on --surface,
  // --accent on --bg, --accent on --surface, --accent on --accent-soft, --on-accent on --accent
})
```

- [ ] **Step 2: Run it and watch it fail**

Run: `pnpm test`
Expected: FAIL, `Cannot find module '../src/contrast.ts'`

- [ ] **Step 3: Implement `src/contrast.ts`**

OKLCH to linear sRGB by the standard matrices, then sRGB companding, then WCAG relative luminance and `(lighter + 0.05) / (darker + 0.05)`. Clamp to gamut before companding: the site's cobalt is outside sRGB at its stated chroma and the browser clips it, so clipping is the correct model of what a reader sees. `tokens()` matches `--([a-z-]+):\s*oklch\(([\d.]+) ([\d.]+) ([\d.]+)\)` within the block for the mode.

- [ ] **Step 4: Run it and watch it pass**

Run: `pnpm test`
Expected: PASS. The suite goes from 39 to 41.

- [ ] **Step 5: Commit**

```bash
git add src/contrast.ts tests/contrast.test.ts
git commit -m "test: hold the stylesheet to the contrast it promises"
```

---

### Task 2: Section accents

**Files:**
- Modify: `src/styles/docs.css` - the header's contrast table, and a new block after the dark-mode tokens
- Modify: `tests/contrast.test.ts` - a third test over the section blocks

**Interfaces:**
- Consumes: `contrast`, `oklch`, `tokens` from Task 1.
- Produces: `[data-section="projects"|"maths"|"ai"]` rules setting `--accent` and `--accent-soft` in both modes.

- [ ] **Step 1: Write the failing test**

```ts
test('every section accent clears 4.5 on bg, on surface, on its own soft, and under on-accent', () => {
  // for section of ['projects', 'maths', 'ai'], for mode of ['light', 'dark']
})

test('a page with no data-section keeps the cobalt', () => {
  // no section rule names :root, and the home page's own stylesheet sets no --accent
})
```

- [ ] **Step 2: Run it and watch it fail**

Run: `pnpm test`
Expected: FAIL - no `[data-section=` rules in `src/styles/docs.css`.

- [ ] **Step 3: Add the section blocks to `src/styles/docs.css`**

These exact values, each already computed and checked:

| Section | Light `--accent` | Light `--accent-soft` | Dark `--accent` | Dark `--accent-soft` |
| --- | --- | --- | --- | --- |
| projects | `oklch(0.5 0.15 150)` | `oklch(0.94 0.03 150)` | `oklch(0.78 0.11 150)` | `oklch(0.3 0.06 150)` |
| maths | `oklch(0.49 0.13 195)` | `oklch(0.94 0.028 195)` | `oklch(0.78 0.11 195)` | `oklch(0.3 0.06 195)` |
| ai | `oklch(0.5 0.19 300)` | `oklch(0.94 0.035 300)` | `oklch(0.78 0.12 300)` | `oklch(0.3 0.07 300)` |

Guide, Course and the home page get no rule: they inherit the cobalt. Mirror the three selectors the file already uses for its light and dark switch.

- [ ] **Step 4: Run it and watch it pass**

Run: `pnpm test`
Expected: PASS, 43.

- [ ] **Step 5: Write the measured ratios into the stylesheet header**

Add one line per section to the contrast block, in the shape the existing lines use (`light / dark`), so the file keeps documenting what it promises.

- [ ] **Step 6: Check it in the browser**

Run: `pnpm build` then look at one page per section in light and dark: `/guide/`, `/projects/`, `/maths/angles/01-distance`, `/ai/statistics/09-bayes-rule`, `/learn/`.
Expected: the accent changes with the section; the Guide, the Course and the home page stay cobalt. Record what else the accent tints (sidebar switch, header, active link) - Review Focus 4. Move from a Maths page to an AI page and watch the view transition for a flash - Review Focus 5.

- [ ] **Step 7: Commit**

```bash
git add src/styles/docs.css tests/contrast.test.ts
git commit -m "feat: give Projects, Maths and AI their own accent"
```

---

### Task 3: Track framing

**Files:**
- Modify: `src/pages/guide/index.md`, `src/pages/projects/index.md`, `src/pages/maths/index.md`, `src/pages/ai/index.md`, `src/pages/learn/index.md`

**Interfaces:**
- Consumes: nothing. Independent of Tasks 1 and 2.

- [ ] **Step 1: Write the five paragraphs**

One paragraph directly under each page's `# ` heading, before whatever it says today, in this shape: what the track teaches, what a reader can do at the end of it, what it assumes. Plain computer-science words. The Guide's names the terminal racing game as the vehicle it teaches Zig through, rather than leaving a reader to infer a theme.

Keep each to about 40 words. Do not touch the frontmatter; do not run Prettier on these files.

- [ ] **Step 2: Check the build**

Run: `pnpm check && pnpm build`
Expected: no errors, 423 pages.

- [ ] **Step 3: Read the five pages**

Expected: each opens with its paragraph, the heading still reads first, and no page repeats itself immediately after.

- [ ] **Step 4: Commit**

```bash
git add src/pages/guide/index.md src/pages/projects/index.md src/pages/maths/index.md src/pages/ai/index.md src/pages/learn/index.md
git commit -m "docs: say what each track is, at the top of its hub"
```
