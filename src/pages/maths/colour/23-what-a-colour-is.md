---
title: "What a colour is"
description: "Three lights and three numbers: why red and green make yellow, what #ff8000 means, colours as points in a cube, mixing two of them, and real colours in your terminal."
group: "Colour"
order: 1
step: 23-what-a-colour-is
---

# What a colour is

All your drawings so far have had one colour, the one of your terminal. That changes now. But a computer knows nothing about "orange" or "a warm evening". It only knows numbers. So which numbers are a colour?

## Three lights

Put a drop of water on a white part of your screen and look closely. You'll see tiny red, green and blue lights. There's no white in there at all.

It works because of your eyes. At the back of each eye there are three kinds of cells for seeing colours. One kind reacts most to long waves of light, one to middle ones and one to short ones. Your brain compares the three, and that's what you see as a colour.

So a screen doesn't need every colour. It needs three lights, and it only has to choose **how bright** each one is:

| Red | Green | Blue | You see |
| --- | --- | --- | --- |
| off | off | off | black |
| full | off | off | red |
| full | full | off | yellow |
| full | full | full | white |

Red and green make **yellow**? With paint they'd make a muddy brown. But paint *takes away* light, and every colour you add makes it darker. A screen *adds* light, and every light you add makes it brighter.

## A byte for each light

How bright is a number from 0 to 255. That's what fits in one byte, a `u8` in Zig. 0 is off and 255 is full.

Three bytes make a colour, and that gives

$$
256 \times 256 \times 256 = 16\,777\,216
$$

colours. If all three numbers are equal, there's no colour in it, only a grey between black and white.

<play-color />

## What #ff8000 means

You've seen colours written like this on web pages. It's the same three bytes, in **hexadecimal**: a way of writing numbers with sixteen digits, 0 to 9 and then a to f for 10 to 15.

Two of those digits are exactly one byte. The first one counts sixteens, and the second one counts ones:

$$
\begin{aligned}
\texttt{ff} &= 15 \times 16 + 15 = 255 \\
\texttt{80} &= 8 \times 16 + 0 = 128 \\
\texttt{00} &= 0
\end{aligned}
$$

So `#ff8000` has all the red, about half of the green number and no blue: orange.

## A colour is a point

Three numbers: you've had that before. In [Cross product](/maths/vectors/10-cross-product#in-3d), three numbers were a **place**. Do the same here, with red to the right, green upwards and blue into the depth. All the colours together fill a cube.

Black is one corner, and white is the one across from it. The greys lie on the straight line between them. The other corners are red, green, blue, yellow, cyan and magenta. The square in the figure is one slice of that cube.

And now everything you know about points works for colours too:

- **How different are two colours?** It's the distance between them, with [one more number](/maths/vectors/08-length-and-direction) under the root.
- **What's between them?** Go part of the way, with the mix from [Easing](/maths/motion/19-easing).

A quarter of the way from red (255, 0, 0) to green (0, 255, 0):

$$
\begin{aligned}
\text{red} &= 255 + (0 - 255) \times 0.25 = 191.25 \\
\text{green} &= 0 + (255 - 0) \times 0.25 = 63.75 \\
\text{blue} &= 0
\end{aligned}
$$

Rounded to whole numbers that's (191, 64, 0).

::: warning Halfway isn't half the light
It's tempting to think that 128 is half as much light as 255. It isn't, it's much less, only about a fifth. And the distance doesn't always match what your eyes say. That's why some mixes look dirty in the middle. The next steps deal with both.
:::

::: tip Try it
What is `#40c0ff` in three numbers? Which of the three lights is the brightest, and what would you call the colour?
:::

## Colour in the terminal

A terminal changes its colour when you write a secret message to it. It starts with the escape character, `\x1b`, just like the ones that move the cursor:

```text
\x1b[48;2;255;128;0m    from here on, the background is 255, 128, 0
\x1b[38;2;255;128;0m    the same for the letters
\x1b[0m                 back to normal
```

Never forget the last one. The terminal doesn't know when you're finished, and it would paint everything after it as well, even when your program has ended.

::: info Do you see wrong colours or none?
Nearly all terminals today can show all 16 million colours, but some older ones can't, such as the Terminal app before macOS 26. There, use another one, like Ghostty or iTerm2.
:::

## In the project

A `Color` is three bytes. `plus` puts two lights on the same spot, and `mix` goes from one colour to another:

<<< @/code/projects/gfx/steps/23-what-a-colour-is/src/color.zig#color

The `+|` is a plus that stops at the largest number. A light can't be brighter than full. With an ordinary `+`, 255 + 128 doesn't fit in a byte, and the program would crash.

Text to colour, and colour to text:

<<< @/code/projects/gfx/steps/23-what-a-colour-is/src/color.zig#hex

`hexToBytes` is in Zig's standard library. It reads two digits for each byte and refuses anything else. And because the function is called `format`, `{f}` in a `print` finds it by itself.

<<< @/code/projects/gfx/steps/23-what-a-colour-is/src/color.zig#paint

```text
$ zig build run
        red           #ff0000  255   0   0
        green         #00ff00    0 255   0
        blue          #0000ff    0   0 255
        red + green   #ffff00  255 255   0
        green + blue  #00ffff    0 255 255
        blue + red    #ff00ff  255   0 255
        all three     #ffffff  255 255 255
        a bit of each #5a5a5a   90  90  90
        orange        #ff8000  255 128   0

from blue to orange
#0000ff #4020bf #804080 #bf6040 #ff8000
```

This page can't show it, but in your terminal there's a patch of colour before each name, and a stripe at the end that goes from blue to orange. Run it!

With `move` you travel through the cube, one slice after another. Red goes to the right, green goes up, and the blue rises and falls:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/23-what-a-colour-is/src/main.zig#move

Each spot is two spaces wide, because a character is about twice as tall as it is wide.

<<< @/code/projects/gfx/steps/23-what-a-colour-is/src/color.zig#test

`color.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/23-what-a-colour-is`.

::: code-group
<<< @/code/projects/gfx/steps/23-what-a-colour-is/src/color.zig [color.zig]
<<< @/code/projects/gfx/steps/23-what-a-colour-is/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/colour/23-what-a-colour-is) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
