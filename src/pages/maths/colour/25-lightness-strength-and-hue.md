---
title: "Lightness, strength and hue"
description: "Colours the way you'd describe them: how light, how strong, and which hue. A hue is an angle, brown is a dark orange, and a good palette is a small loop."
group: "Colour"
order: 3
step: 25-lightness-strength-and-hue
---

# Lightness, strength and hue

You have a nice orange, `#ff8000`, and you want a darker one for its shadow. And then a green that goes well with it, just as strong. Which numbers do you change?

With red, green and blue that's guesswork. They tell a screen what to do, but nobody thinks of colours like that. You'd say "darker", "less loud", "the same, but green". So let's have three numbers that say exactly that.

## Three better numbers

- **Lightness**: how light it looks. 0 is black, and 1 is white.
- **Strength**: how far it is from grey. 0 is grey, and the strongest colours on a screen have about 0.3. The usual word is *chroma*.
- **Hue**: which colour it is, red or yellow or blue.

The first two go from little to much. The hue is different. Red goes over into orange, then yellow, green, blue, purple, and then you're back at red. It goes in a **circle**. So a hue is an angle, in degrees: 30 is red, 110 yellow, 140 green and 260 blue.

<play-tone />

These three numbers are called **OKLCH**, for lightness, chroma and hue. (The "OK" is a joke by the inventor, Björn Ottosson: it does an OK job.) You can write them straight into a web page. This site's own colours are written that way, and the ink you're reading is `oklch(0.25 0.045 266)`.

## You know this already

An angle and a distance from the middle: that's a point on a circle, from [Sine and cosine](/maths/angles/03-sine-and-cosine). With the strength as the radius:

$$
\begin{aligned}
a &= \text{strength} \times \cos(\text{hue}) \\
b &= \text{strength} \times \sin(\text{hue})
\end{aligned}
$$

And back again with the distance and with [Which way?](/maths/angles/04-which-way). So a colour is again a point in space: $a$ and $b$ on the floor, and the lightness is the height. The greys are the line straight up in the middle.

It's the same set of colours as in the cube. Only the places have changed, so that colours that **look** equally different are about equally far apart.

## From red, green and blue

How do you get there? In three steps, and each one copies something your eye does:

1. **Numbers to light**, as in [Half the light](/maths/colour/24-half-the-light).
2. **Light to the three kinds of cells** in your eye. Red light reaches all three of them, but not equally. So each cell gets a mix: so much of the red, so much of the green, so much of the blue. That's a [matrix](/maths/transforms/12-what-a-matrix-is), with three rows for three cells.
3. **A cube root**, because the eye is bad at telling bright things apart, and then another matrix that takes the cells' answers apart into lightness, $a$ and $b$.

Where do the numbers in the two matrices come from? Nobody worked them out on paper. People looked at lots of colours and said which ones look equally light or equally strong, and the numbers were chosen to fit their answers. You copy them. You don't need to learn them.

## What it's good for

**It tells you how light something really looks.** Yellow, `#ffff00`, and blue, `#0000ff`, both have lights that are fully on. But yellow has a lightness of 0.97 and blue of 0.45. That's why yellow writing on white is impossible to read.

**Shades.** Change the lightness and leave the hue. By the way, that's where brown comes from. There's no brown in a rainbow. Brown is a **dark orange**: `#ff8000` has the hue 53, and the brown `#804000` has 55.

**A palette.** Take one lightness and one strength, and go round the circle in equal steps. With five colours that's 360 / 5 = 72 degrees each. No colour shouts louder than the others, and that's what you want for the lines in a chart or the players in a game.

::: warning Not every colour exists on a screen
A strong, dark yellow or a very strong turquoise can't be made with your screen's three lights. One of them would need less than no light. So check whether it fits. If it doesn't, take away strength until it does, and leave the lightness and hue alone. Just cutting the numbers off at 0 and 255 can turn it into another hue.
:::

::: tip Try it
You need eight colours for eight players. How many degrees are between them? And the first is at 20: what's the hue of the last one?
:::

## In the project

A `Tone` is the three numbers, and `of` finds them for any colour. The angle and the distance come from the first stage's files:

<<< @/code/projects/gfx/steps/25-lightness-strength-and-hue/src/hue.zig#tone

`lights` goes the other way. The opposite of a cube root is to multiply a number by itself twice.

To get a colour for the screen, it must fit. If it doesn't, we search for the strongest that does, by halving. It's the same trick as looking a word up in a dictionary:

<<< @/code/projects/gfx/steps/25-lightness-strength-and-hue/src/hue.zig#fits

```text
$ zig build run
         lightness  strength  hue
#ff0000       0.63      0.26   29
#ffff00       0.97      0.21  110
#00ff00       0.87      0.29  142
#0000ff       0.45      0.31  264
#ff8000       0.73      0.19   53
#804000       0.44      0.11   55
```

Before each line there's a patch, and below there's a stripe with all the hues. It has no light and no dark places, as a rainbow made with red, green and blue would have. Then comes a palette, from light to dark:

```text
#fac8d6  #e183a1  #ac5371  #6d3046
#f1d2ad  #d39747  #9f6700  #643f00
#c0e2bf  #74b873  #438644  #255426
#abe2f1  #28b7d4  #00829a  #005160
#d5d2fe  #a198eb  #7267b6  #463e75
```

It's written by one short function. The light and the dark shades are a bit weaker, because strong colours don't fit there:

<<< @/code/projects/gfx/steps/25-lightness-strength-and-hue/src/main.zig#palette

With `move`, all the hues go round the circle together. The colours change all the time, and still they always go together, because the angles between them stay the same:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/25-lightness-strength-and-hue/src/main.zig#move

<<< @/code/projects/gfx/steps/25-lightness-strength-and-hue/src/hue.zig#test

`hue.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/25-lightness-strength-and-hue`.

::: code-group
<<< @/code/projects/gfx/steps/25-lightness-strength-and-hue/src/hue.zig [hue.zig]
<<< @/code/projects/gfx/steps/25-lightness-strength-and-hue/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/colour/25-lightness-strength-and-hue) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
