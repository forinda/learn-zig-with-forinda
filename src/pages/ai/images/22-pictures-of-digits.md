---
title: "Pictures of digits"
description: "A picture is a grid of numbers. Read 60,000 handwritten digits from the files of MNIST, draw them in the terminal, and find out how far you get without a network."
group: "Images"
order: 1
step: 22-pictures-of-digits
---

# Pictures of digits

You read a scribbled 4 without thinking about it. But try to explain how: "two lines that cross"? So does an x. "Open at the top"? Not everyone writes it like that. Nobody has ever written down rules for it that work.

So let a network find the rules from examples. That's what this stage is about. At its end, you'll have a network that names what is in a photo. We begin with digits, since they're small, and since there are 70,000 of them that somebody has already labelled.

## A picture is a grid of numbers

A computer doesn't see a 5. It sees this:

<play-pixels />

Each little square is a **pixel**, and has one number for how dark it is. You know that from [Pictures from files](/maths/image-processing/38-pictures-from-files), where you changed such numbers. Now you go one step further: from the numbers to what's in the picture.

(The digits in the figures are drawn by a small program, each one a bit different. The real ones are coming up.)

These digits have 28 rows and 28 columns, so 784 numbers. Each one is a byte, from 0 for empty paper to 255 for full ink. At the edges of a stroke you find numbers in between.

## MNIST

The pictures come from a collection called **MNIST**. American office workers and school pupils wrote them, and since 1998 nearly everyone who builds networks has started with them.

There are two parts. You learn from 60,000 pictures, and judge with 10,000 others, written by different people. You know why from [Train, validate, test](/ai/learning-from-data/14-train-validate-test).

You need four files, 11 MB together. Put them into a folder `data` next to your `build.zig`:

```sh
mkdir data
cd data
curl -O https://storage.googleapis.com/cvdf-datasets/mnist/train-images-idx3-ubyte.gz
curl -O https://storage.googleapis.com/cvdf-datasets/mnist/train-labels-idx1-ubyte.gz
curl -O https://storage.googleapis.com/cvdf-datasets/mnist/t10k-images-idx3-ubyte.gz
curl -O https://storage.googleapis.com/cvdf-datasets/mnist/t10k-labels-idx1-ubyte.gz
cd ..
```

Don't put them into git. Data that anyone can download again doesn't belong there.

## A file that says how long it is

The files are packed with gzip, and Zig can unpack that by itself. What comes out has a format of its own, called IDX. It couldn't be simpler. Here are the first 16 bytes of the pictures to learn from:

| Bytes | Value | What it means |
|---|---|---|
| 0 0 | | always 0 |
| 8 | | the numbers are bytes |
| 3 | | three sizes follow |
| 0 0 234 96 | 60,000 | pictures |
| 0 0 0 28 | 28 | rows |
| 0 0 0 28 | 28 | columns |

And after that, 47,040,000 pixels, nothing else. The file with the answers looks the same, with a single size and then one byte for each answer.

Each size has four bytes, the largest one first: 234 × 256 + 96 = 60,000. You know this order from [Binary files](/guide/file-io/45-binary-files) as **big endian**.

So before you use the numbers, you can check them. The first four bytes must be right. The sizes multiplied must give just as many bytes as there are. And there must be as many answers as pictures. That's worth it: if a download stops halfway, or the server sends an error page instead, you want to know at once, and not after an hour of learning.

## The network gets a long line

What does a network get to see? In [Layers](/projects/neural-network/04-layers), an example was always a row of numbers. So we take the picture apart, and lay its rows one after another:

<play-unroll />

The pixel in row $r$ and column $c$ ends up at place $28r + c$. Nothing is lost. But for you, the picture is gone: you can hardly see a digit in that line. For the network it was never there. It doesn't know that place 300 and place 328 are neighbours, one above the other. Keep that in mind. We'll come back to it in two steps.

## How far do you get without a network?

Before you build something clever, try something simple. Otherwise you don't know what the clever thing is worth.

Here's a simple idea. Take all 5,923 zeros, and calculate the average for each pixel. That gives you a typical zero. Do that for each digit:

<play-typical />

Now comes a new picture. Compare it with all ten averages, pixel by pixel, and take the one that's closest. "How close" is the sum of the squares of all differences, just like the length of an arrow in [Length and direction](/maths/vectors/08-length-and-direction), only with 784 numbers instead of 2.

```text
the closest average is the right one:
  0: 89.6%
  1: 96.2%
  2: 75.7%
  3: 80.6%
  4: 82.6%
  5: 68.6%
  6: 86.3%
  7: 83.3%
  8: 73.7%
  9: 80.7%
  all: 82.03%
```

82%! With guessing you'd get 10%. Ones are easy, since they nearly all look alike. Fives aren't, because everyone writes them differently, and the average of all of them is a blur that doesn't look much like any of them.

So that's the number to beat. A network with 83% would be nothing to be proud of.

::: tip Try it
In the third figure, look at the average of the 1 and of the 5 with all 60 pictures. For which one could you more easily say what's typical? Compare that with the table.
:::

## In the project

The pictures stay bytes. As `f64`, the 60,000 of them would need 376 MB instead of 47.

<<< @/code/projects/ai/steps/22-pictures-of-digits/src/digits.zig#pictures

Reading them means checking the sizes, and then remembering where in the file everything is:

<<< @/code/projects/ai/steps/22-pictures-of-digits/src/digits.zig#read

Zig's `flate` unpacks gzip. It reads from a reader and is one itself, so it doesn't matter where the bytes come from:

<<< @/code/projects/ai/steps/22-pictures-of-digits/src/digits.zig#load

And the averages:

<<< @/code/projects/ai/steps/22-pictures-of-digits/src/digits.zig#typical

`zig build run` draws the first four pictures. Three modes move until you press Ctrl+C:

```sh
zig build run -- scan      # a magnifier shows the numbers of a picture
zig build run -- unroll    # row after row goes into the long line
zig build run -- typical   # the average of more and more pictures
```

If the files are missing, the program tells you where to get them. The tests don't need them. They have two pictures of their own, with 2 × 3 pixels, written by hand:

<<< @/code/projects/ai/steps/22-pictures-of-digits/src/digits.zig#test

`digits.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/22-pictures-of-digits`.

::: code-group
<<< @/code/projects/ai/steps/22-pictures-of-digits/src/digits.zig [digits.zig]
<<< @/code/projects/ai/steps/22-pictures-of-digits/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/images/22-pictures-of-digits) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
