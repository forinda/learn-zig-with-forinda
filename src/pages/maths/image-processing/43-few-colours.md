---
title: "Few colours"
description: "A photo in black and white that still looks grey, and a program that finds by itself which colours a picture needs."
group: "Image processing"
order: 6
step: 43-few-colours
---

# Few colours

A newspaper has only black ink. And yet there are grey photos in it. How?

And the other way round: you want to make pixel art out of a photo, with eight colours. Which eight? This step has an answer to both, and the second one is your first piece of **machine learning**.

## Black and white that looks grey

The simple way: each pixel takes the nearest colour that there is. With black and white, that's a cut, and everything between is lost.

<play-dither />

Now press *Passed on*. There are still only black and white pixels, not a single grey one. But the coins look round, and the light on the left is back.

The trick is to be honest about the mistake. A pixel should have had 0.2 of the light, and it got black. So 0.2 is **missing**. Don't forget that, but hand it on to the neighbours that are still to come. They now want a little more light than their own. At some point it's enough, one of them gets white, and then it's too much, and that's passed on as well.

In 1976 Robert Floyd and Louis Steinberg worked out how to share it, in sixteenths:

| | the pixel | 7 |
|---|---|---|
| **3** | **5** | **1** |

Seven parts go to the right, and the rest to the three below. Together that's 16, so nothing gets lost. From afar, your eye takes the average of many pixels, and the average is right.

As always with averages, it only works with **light**. And there's a detail that's easy to miss. If a pixel gets white although it only wanted 0.3, then it has 0.7 too much. The next ones start with a debt, so what they want can be **less than 0**. Leave it like that. If you set it to 0, you forget the debt, and everything gets too bright.

## Which colours?

Eight colours for a photo. You could take the eight most frequent ones, but then they'd all be the same dark green of the table, eight times over. You'd rather have one for the table, one for gold, one for copper.

So look at all the colours as dots. Colours that are alike lie close together, so there are heaps. What we want is the **middle of each heap**. But the program doesn't know which dot belongs to which heap, and it doesn't know the middles either. If it knew the one, the other would be easy.

So it begins with a guess, any guess. And then:

1. Each dot goes to the nearest of the chosen colours.
2. Each chosen colour moves to the middle of the dots that came to it.
3. Again, until nothing moves any more.

<play-means />

Watch them spread. Nobody told the program that there's gold and copper. It found that in the numbers, by itself. That's called **k-means**, because it finds *k* middles, and it's used for much more than pictures: to sort customers, texts or stars into groups.

It can go wrong as well. With a bad start, two colours share a heap, and another heap gets none. That's why the program guesses cleverly. It begins with any pixel, and then always takes the colour that's **furthest away** from all it has already.

::: tip Try it
Five dots on a line: 1, 2, 3, 10 and 12. You look for two middles and begin with 1 and 2. Do the rounds on paper, until nothing moves.
:::

## In the project

The nearest colour. Red, green and blue are three directions, so the difference is a [distance](/maths/angles/01-distance), with one more number:

<<< @/code/projects/gfx/steps/43-few-colours/src/few.zig#nearest

Passing on the rest. Only two rows are needed at a time, this one and the next:

<<< @/code/projects/gfx/steps/43-few-colours/src/few.zig#dither

And the search for the colours:

<<< @/code/projects/gfx/steps/43-few-colours/src/few.zig#means

`zig build run` shows a piece of the photo in black and white, both ways, and then the whole photo with six colours that it chose itself:

```text
$ zig build run
…
six colours, after 8 rounds
        #3f504a  38 of 100 pixels
        #aeb1b5   6 of 100 pixels
        #cba14a  12 of 100 pixels
        #909295   6 of 100 pixels
        #a0683e   9 of 100 pixels
        #313f3a  29 of 100 pixels
```

Two greens for the table, one in the light and one in the shade. Two silvers, gold and copper. That's a good description of the photo, in six lines.

```sh
zig build run -- colors photo.ppm 8   # makes colors.ppm, with eight colours
zig build run -- move                 # from two colours to twelve, and Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/43-few-colours/src/main.zig#move

<<< @/code/projects/gfx/steps/43-few-colours/src/few.zig#test

`few.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/43-few-colours`.

::: code-group
<<< @/code/projects/gfx/steps/43-few-colours/src/few.zig [few.zig]
<<< @/code/projects/gfx/steps/43-few-colours/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/image-processing/43-few-colours) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
