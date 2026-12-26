---
title: "Brightness and contrast"
description: "Count how often there's each number, stretch a dull photo until it shines, and find the best place to cut it into dark and bright."
group: "Image processing"
order: 2
step: 39-brightness-and-contrast
---

# Brightness and contrast

A photo through a dirty window: everything is grey, and nothing really dark or bright. The coins are all there, but you have to look twice.

What's wrong with it, in numbers? To see that, forget for a moment *where* the pixels are, and only **count** them.

## Counting

How many pixels have the number 0? How many have 1? And so on, up to 255. The 256 answers, drawn as bars, are called a **histogram**:

<play-levels />

You can read a photo from its bars. All on the left: it's too dark. All on the right: too bright. All in one heap in the middle: it's dull. The difference between dark and bright is called **contrast**, and there's hardly any.

## Stretching

So pull the heap apart. Take the darkest number that occurs, and make it 0. Take the brightest, and make it 255. Everything in between goes along:

$$
n' = \frac{(n - \text{low}) \cdot 255}{\text{high} - \text{low}}
$$

If the darkest is 100 and the brightest 150, then 110 becomes $10 \cdot 255 / 50 = 51$.

There's a trap. A single white speck is enough, and the brightest number is 255 already. Then nothing gets stretched. So leave out the outermost pixels, one in 200 at each end. They end up at 0 and at 255, and nobody notices.

## A table of 256 answers

Whatever you do to the brightness, there are only 256 possible questions: what becomes of 0, of 1, of 2? So work out the 256 answers **once**, and then just look them up for each pixel. A photo from a phone has twelve million pixels. Twelve million times looking up is quick, and twelve million times a fraction isn't.

It also makes the code simple. Stretching, evening out and cutting are three ways to fill a table, and there's only one function that uses it.

## Evening out

Stretching doesn't help if the photo has both, a bright sky and a dark wood. The bars already reach from one end to the other. But in the wood you still can't see anything.

Another idea: give the numbers that occur **often** more room. For each number, ask how large the share of pixels is that are as dark or darker. If it's half of them, the new number is half of 255. So each number is used about equally often.

It gets a lot out of a dark corner. It also makes noise louder, and photos may look strange. Try it above. For looking at things it's good, and for a holiday album rather not.

## Black or white

To count the coins, the program has to know what's coin and what's table. The simplest way is a cut: every pixel above a certain number is coin.

<play-cut />

But which number? You can try until it looks right. A program needs a rule. In 1979 Nobuyuki Otsu found one that's still used everywhere.

A cut makes two heaps, a dark one and a bright one. Each has a middle. A good cut is one where the two middles are far **apart**. And neither heap should be tiny, or you'd only cut off a few specks. So for each of the 256 cuts, work out

$$
\text{dark} \cdot \text{bright} \cdot \text{apart}^2
$$

where *dark* and *bright* are the numbers of pixels in the heaps. The largest one wins. With the counts from the histogram that's 256 short steps, and the photo doesn't have to be looked at again.

And yet: look closely at the copper coin on the far right, after pressing Best. It's gone. It lies in the shade, and Otsu's rule knows nothing about coins or lamps, only about two heaps.

Move the cut to 90, and the coin is back, but not all of it. Its rim has the number 73, and the table beside the lamp goes up to 88. So **no** cut gets everything right, because one number has to do for the whole photo. We'll need better ideas, and they come in the next steps.

::: tip Try it
A tiny photo has the numbers 20, 30, 200 and 210. Work out dark · bright · apart² for a cut after 20 and for one after 30. Which is better?
:::

## In the project

Counting:

<<< @/code/projects/gfx/steps/39-brightness-and-contrast/src/levels.zig#count

The tables:

<<< @/code/projects/gfx/steps/39-brightness-and-contrast/src/levels.zig#change

And the best cut:

<<< @/code/projects/gfx/steps/39-brightness-and-contrast/src/levels.zig#split

```text
$ zig build run
dull
             █
             █
             █
             █
             █  ▄
            ▆█▄▇█▁
--------------------------------

stretched, and the best cut is at 110
  █
  █    ▆
  █▂▅▆██
 ▅██████
 ███████               ▃ ▄ ▂
▇███████▂ ▂▂▁▂▂▃▅▄▄▅▅▅▇█▆█▆█▃▁▂▂
-------------^------------------
```

In the lower bars, the heap on the left is the table, and the flat hill on the right is all the coins. The cut lies between them.

```sh
zig build run -- stretch photo.ppm   # makes stretch.ppm, and there's also even and split
zig build run -- move                # the cut goes through all numbers, and Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/39-brightness-and-contrast/src/main.zig#move

<<< @/code/projects/gfx/steps/39-brightness-and-contrast/src/levels.zig#test

`levels.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/39-brightness-and-contrast`.

::: code-group
<<< @/code/projects/gfx/steps/39-brightness-and-contrast/src/levels.zig [levels.zig]
<<< @/code/projects/gfx/steps/39-brightness-and-contrast/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/image-processing/39-brightness-and-contrast) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
