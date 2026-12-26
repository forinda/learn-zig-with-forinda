---
title: "Half the light"
description: "The number 128 gives only about a fifth of the light of 255. Why that's so, how to get from numbers to light and back, and how to mix colours without a dirty middle."
group: "Colour"
order: 2
step: 24-half-the-light
---

# Half the light

Fade from red to green with the mix from [the last step](/maths/colour/23-what-a-colour-is), and look at the middle. It's (128, 128, 0), a dark, muddy olive. But if you had a red lamp and a green one, and turned one down while you turned the other up, you'd see a bright yellow on the way.

The sum was right. It was only done with the wrong thing. We mixed **numbers**, and we wanted to mix **light**.

## Look for yourself

<play-squint />

Half black and half white is half the light of white. You'd expect it to match 128, the number in the middle. But it matches **188**.

(If it doesn't work, your browser may be zoomed in or out. Set it to 100 %.)

## Why not simply count the light?

Think of a dark room. You light one candle, and the difference is huge. Then think of the same room with a hundred candles, and light one more. You won't notice a thing, though it's just as much light as before.

Your eyes are good at telling dark things apart, and bad at it with bright ones. Now there are only 256 numbers for each light. If they were spread evenly over the light, the dark ones would be too far apart, and you'd see steps in every night sky. At the bright end there would be far more than you need.

So the numbers are spread as your **eyes** need them: close together in the dark, far apart in the light.

<play-light />

The curve is called **gamma**, and the exact one that nearly all screens and pictures use is called **sRGB**.

## From a number to light

First divide the number by 255, so that it goes from 0 to 1. We'll call that the *part*. Then:

$$
\text{light} = \left( \frac{\text{part} + 0.055}{1.055} \right)^{2.4}
$$

For 128, the part is 0.502. Add 0.055 and divide by 1.055, and you have 0.528. To the power of 2.4, that's 0.216. So 128 gives 22 % of the light, and not 50 %.

A power like 2.4 lies between "times itself" and "times itself twice". You don't have to work it out by hand, `std.math.pow` does it.

The way back is the same, in the opposite order:

$$
\text{part} = 1.055 \times \text{light}^{1 / 2.4} - 0.055
$$

Half the light, 0.5, gives a part of 0.735, and times 255 that's 188.

::: info And the very dark numbers?
Right at the start, from 0 to 10, there's a short straight piece: the part divided by 12.92. The curve alone wouldn't reach 0 there. It's one more line in the code, and otherwise you can forget about it.
:::

## Mix the light

Now the dirty middle is easy to mend. Three steps:

1. Turn the numbers into light.
2. Mix, as always.
3. Turn the light back into numbers.

For red to green, halfway: both give half of their light, and half the light is 188. So the middle is (188, 188, 0), a clear yellow.

<play-fade />

Now try black to white. There the **upper** stripe looks more even, though it only mixed numbers. That's no surprise: the numbers were made for your eyes.

| Use light for | Use numbers for |
| --- | --- |
| mixing coloured light, blurring, making pictures smaller, glass, fog, lamps | steps that should look even, such as a scale of greys |

The rule: ask what would happen **in the real world**. When light really adds up, work with light.

::: warning Never do it halfway
The most common mistake is to convert once and forget to convert back, or to do it twice. Then everything is far too dark or washed out. If a picture looks like that, look for this first.
:::

::: tip Try it
A photo is made half as large, and each new dot is the average of four: two white ones and two black ones. Which number should it have? And which one does a program write that only averages the numbers?
:::

## In the project

The two ways are two short functions:

<<< @/code/projects/gfx/steps/24-half-the-light/src/light.zig#curve

And the mix goes there and back. `ease.mix` in the middle is the one you've had since Easing:

<<< @/code/projects/gfx/steps/24-half-the-light/src/light.zig#mix

```text
$ zig build run
number  light
     0     0 %
    64     5 %
   128    22 %
   188    50 %
   255   100 %

halfway   numbers  light
          #808000  #bcbc00
          #804080  #bc5cbc
          #808080  #bcbcbc
```

The program shows more than that: a patch for each grey, the test with the lines in your terminal's own characters, and two stripes for each pair of colours. They're only colour, so they're left out here.

With `move`, two patches fade from red to green and back at the same time. The left one mixes numbers, and the right one mixes light. Look at the left one in the middle: it gets darker, as if somebody had dimmed the lamp.

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/24-half-the-light/src/main.zig#move

<<< @/code/projects/gfx/steps/24-half-the-light/src/light.zig#test

The second test matters most. If you turn a number into light and back, it must be the same number, for all 256. Otherwise a picture would change a little each time you touch it.

`light.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/24-half-the-light`.

::: code-group
<<< @/code/projects/gfx/steps/24-half-the-light/src/light.zig [light.zig]
<<< @/code/projects/gfx/steps/24-half-the-light/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/colour/24-half-the-light) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
