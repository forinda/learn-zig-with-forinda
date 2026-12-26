---
title: "See-through colours"
description: "One formula for glass, shadows and fog, why the order of the layers matters, and how night falls over a landscape."
group: "Colour"
order: 4
step: 26-see-through-colours
---

# See-through colours

Until now, whatever you drew last hid everything under it. But look out of a window on a misty morning. You see the pane, and the garden through it, and the far trees through the fog. All of them are partly there.

It takes one more number for each colour, and a formula you've known since [Easing](/maths/motion/19-easing).

## How much it hides

Give a colour a fourth number: **how much it hides** of what's under it. 0 hides nothing, like clear air. 1 hides everything, like a wall. 0.5 is a pane of coloured glass that lets half of the light through. The usual name for it is **alpha**.

$$
\text{seen} = \text{top} \times \text{alpha} + \text{under} \times (1 - \text{alpha})
$$

So much of the one, and the rest of the other. Take blue glass that hides 0.25, over something red. In light, from 0 to 1:

$$
\begin{aligned}
\text{red} &= 0 \times 0.25 + 1 \times 0.75 = 0.75 \\
\text{blue} &= 1 \times 0.25 + 0 \times 0.75 = 0.25
\end{aligned}
$$

Does it look familiar? It's `mix`. A see-through colour is a point on the way from what's under it to its own colour, and alpha says how far.

<play-glass />

It's real light that comes through, so we mix the light and not the numbers, as in [Half the light](/maths/colour/24-half-the-light).

::: info On web pages
There, alpha is often a fourth byte: `#0000ff80` is a blue that hides 128 / 255, about half. Most web pages and drawing programs mix the numbers, so the same alpha looks a bit darker there than here.
:::

## The order matters

Put two panes on top of each other, and start with the lowest: first it over the paper, then the next one over the result.

A red pane over a blue one doesn't look like a blue one over a red one. If each hides half, you see half of the top one, but only a quarter of the lower one, because half of *its* half is hidden again. And a quarter of the paper is left:

$$
0.5 \qquad 0.5 \times 0.5 = 0.25 \qquad 0.5 \times 0.5 = 0.25
$$

So with see-through things, draw from the back to the front. Always.

## Fog

Fog is glass with no edge. Each kilometre of it hides a part of what's behind it. Say the fog hides half after 2 km. After another 2 km it hides half of the half that was left:

| Distance | Still there | Hidden by fog |
| --- | --- | --- |
| 0 km | 1 | 0 |
| 2 km | 0.5 | 0.5 |
| 4 km | 0.25 | 0.75 |
| 6 km | 0.125 | 0.875 |

$$
\text{alpha} = 1 - 0.5^{\,\text{distance} / \text{half}}
$$

You had this formula in Easing too, for following a goal that moves: half of what's left, again and again. There it was time, and here it's distance.

Fog is a gift for anyone who draws landscapes. It shows how far away something is, for nothing.

## When night falls

At dusk, nothing lies *over* the hills. There's less light falling **on** them, and what's left is bluish. So that's a different sum: each light gets multiplied by how much of it the lamp has.

$$
\text{seen} = \text{colour} \times \text{lamp}
$$

In white light, with all three at 1, nothing changes. In a light with 0.5 red, everything has half of its red. And where a thing gives back no blue, the bluest lamp can't make it blue. That's also what coloured glass does if you look *through* it at a lamp.

<play-dusk />

::: tip Try it
Three panes lie on a lamp, and each hides half. How much of the lamp do you still see? And the fog hides half after 3 km: how much does it hide of a mountain 9 km away?
:::

## In the project

There's hardly any code, because you've written it already:

<<< @/code/projects/gfx/steps/26-see-through-colours/src/blend.zig#over

<<< @/code/projects/gfx/steps/26-see-through-colours/src/blend.zig#fog

Only the coloured light is a new sum:

<<< @/code/projects/gfx/steps/26-see-through-colours/src/blend.zig#tint

```text
$ zig build run
red over blue
0.00  #0000ff
0.25  #8900e1
0.50  #bc00bc
0.75  #e10089
1.00  #ff0000

two panes that hide half, on white
red on top   #e189bc
blue on top  #bc89e1

a dark hill in fog that hides half after 2 km
0.00  #184028
1.00  #778588
2.00  #97a3ab
4.00  #b5bfcb
8.00  #c7d1e0
```

Below that, the program paints the hills from the figure in your terminal. There's only one green for all of them:

<<< @/code/projects/gfx/steps/26-see-through-colours/src/main.zig#landscape

The hills are drawn from far to near, and each one hides the ones behind it. The lamp comes last, because it shines on everything, on the fog too.

A mode for each thing that moves. With `glass`, a pane slides over stripes. With `move`, night falls over the hills, and then it gets light again:

```sh
zig build run -- glass   # Ctrl+C stops them
zig build run -- move
```

<<< @/code/projects/gfx/steps/26-see-through-colours/src/main.zig#glass

<<< @/code/projects/gfx/steps/26-see-through-colours/src/main.zig#move

<<< @/code/projects/gfx/steps/26-see-through-colours/src/blend.zig#test

That's the end of Colour. You can say what a colour is, mix it properly, choose ones that go together, and put them on top of each other. Next comes **drawing**: lines and shapes, dot by dot, until there's a lit 3D road.

`blend.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/26-see-through-colours`.

::: code-group
<<< @/code/projects/gfx/steps/26-see-through-colours/src/blend.zig [blend.zig]
<<< @/code/projects/gfx/steps/26-see-through-colours/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/colour/26-see-through-colours) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
