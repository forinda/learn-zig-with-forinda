---
title: "Brand"
description: "How Zero to Hero in Zig looks and why: the switchback mark, Agama's colours in OKLCH, Geist, shape, the road motif, the voice, and where each lives in the site's code."
group: "Welcome"
order: 4
---

# Brand

Zero to Hero in Zig is a free course that teaches Zig by building **Tour**, a cycling race in a terminal. The look
comes from that ride: the road the course follows, and **Agama**, the lizard who rides it. This page is the reference
for the site and for anything else that shows the course: a README, slides, a post.

## The mark

<img src="/logo.svg" alt="The mark: a Z drawn as a switchback road with a dashed centre line, an orange dot at its end, on a cobalt tile" width="96" height="96" />

A **Z drawn as a switchback road**, the kind a mountain stage climbs, with its dashed centre line and an orange dot at
the end: the rider, about to finish. It is a Z for Zig, a road for Tour, and a route from start to finish for the
course. It is drawn on a 64-unit grid, so it stays readable at 16 pixels, where the centre line fades and the Z
remains.

| File | Use it for |
|---|---|
| [`logo.svg`](/logo.svg) | The default: the site header, the footer, READMEs, avatars |
| `favicon.ico`, `apple-touch-icon.png` | Browsers that don't take SVG icons; iOS home screens (full-bleed, iOS rounds it) |
| `og.png` | The picture shown when a link to the site is shared |

The course is called **Zero to Hero in Zig**; the game is **Tour** (its title screen says *Terminal Tour*); the
mascot is **Agama**.

## Colour

The palette is Agama's. The red-headed agama lizard has a **cobalt** body and an **orange** head, and so does the
course's mascot. Cobalt marks what you can act on and where you are: links, the primary button, the current page and
section. Orange is the road and the rider: the mark, the kilometre stones, the road's centre line, how far you've come.
Neutrals lean towards the same blue, like tarmac at dusk, and dark mode is the same road at night.

Every colour is written in [OKLCH](https://www.w3.org/TR/css-color-4/#ok-lab) (lightness, chroma, hue). Lightness is
set per role, so a role keeps its contrast, and dark mode is a remap of those lightnesses rather than an inversion.

| Role | Light | Dark | What it's for |
|---|---|---|---|
| `--bg` | `oklch(0.985 0.005 265)` | `oklch(0.185 0.032 266)` | The page |
| `--surface` | `oklch(0.962 0.01 265)` | `oklch(0.225 0.036 266)` | Code, quizzes, the footer |
| `--fg` | `oklch(0.25 0.045 266)` | `oklch(0.95 0.01 265)` | Text: navy ink, not black |
| `--muted` | `oklch(0.47 0.035 265)` | `oklch(0.76 0.03 265)` | Secondary text |
| `--accent` | `oklch(0.5 0.19 262)` | `oklch(0.78 0.12 255)` | Cobalt: links, buttons, where you are |
| `--brand` | `oklch(0.69 0.19 40)` | `oklch(0.72 0.18 42)` | Orange: fills and edges only, never text |
| `--brand-ink` | `oklch(0.53 0.17 38)` | `oklch(0.78 0.15 48)` | Orange that can be text (XP) |
| `--term-bg` | `oklch(0.27 0.045 266)` | `oklch(0.15 0.03 266)` | The terminal: Tour's screen and program output |
| `--ok`, `--bad`, `--warn` | hues 150, 25, 65 | the same, lighter | Right and wrong answers, compiler errors, warnings |

Every text colour has at least **4.5:1** contrast on the backgrounds it sits on, in both modes (WCAG 2.2 AA);
`src/styles/docs.css` lists the ratios. The orange is too light for text on a light page, which is why it only fills
and edges, and text that has to be orange uses `--brand-ink`. Right and wrong always come with a word (*Right answer*,
*Your pick*, *compiler error*) as well as a colour.

## Type

One family, **Geist**, in two cuts:

- **Geist** for everything you read and for headings: Guide pages at 17 px with a line height of 1.7, lines under 80
  characters. Headings are semibold (650) and tighten as they grow: -0.015em at 20 px, -0.035em at 42 px, -0.05em
  for the home page's display line.
- **Geist Mono** for code, terminal output, Tour's screen and the kilometre stones' numbers: things that are code, or
  that a terminal would print.

A page uses three heading sizes (42, 26 and 20 px); the home page adds one display size. Geist's sans and mono share
their proportions, so code sits in a sentence without jumping out of it, and both are open source (OFL).

## Shape

- **Corners:** 8 px on controls and callouts, 14 px on code, quizzes and cards. Rounded enough to feel friendly, not
  so round that a page reads as a toy. Buttons and progress are pills.
- **Spacing:** steps of 4 and 8 px. A heading sits closer to what it introduces than to what comes before it.
- **Depth:** hairline borders first. Shadows only where something sits above the page: the terminal on the home page.

## The road

The course is a route, so the site draws one, sparingly:

- **The centre line:** a dashed orange line. It runs under the home page's hero and down its route, marks each Guide
  page's *In the game* section, and fills the lesson header one dash per step as you go.
- **Kilometre stones:** the part's number on an orange stone with a rounded top, on the home page's route and at the
  top of each Guide page. Projects are `P1` to `P5`.
- **The finish:** a chequered square, once, where the parts end and the projects begin.

Use the road where it shows a place in the course or progress along it, never as decoration.

## Agama

Agama is hand-drawn SVG in `public/art/`: a thick dark outline, flat fills in the palette above, a cycling helmet in
Zig's orange. Each part and project has one picture of Agama doing that part's work. On the site Agama appears at the
start of a part, on the home page and in the README; not on every page.

## Voice

Plain sentences, terms explained the first time, nothing that wasn't run. Say what the reader will do ("Start with
Part 1"), not what the course is ("an innovative learning experience"). No "simply" or "just". The house rules are in
[CONTRIBUTING.md](https://github.com/forinda/learn-zig-with-forinda/blob/main/CONTRIBUTING.md#writing-a-page).

## Where it lives

- `src/styles/docs.css`: the colour roles, type and every page's look, on top of `@clarusjs/theme-docs` (nothing
  forked).
- `src/styles/home.css`, `src/layouts/home-layout.tscl` and `src/components/course-map.tscl`: the home page and its route.
- `src/components/course-wayfinding.tscl`: where a Guide page is in the course. `src/parts/course-footer.tscl`: the footer.
- `public/code-output.js`: marks output blocks that hold a compiler error.
- `public/`: the mark, the icons and `og.png`.
