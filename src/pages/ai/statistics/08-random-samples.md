---
title: "Random samples"
description: "How a computer throws dice, why the average of many throws settles down, how fast it does, and why the bell curve turns up everywhere."
group: "Statistics"
order: 1
step: 08-random-samples
---

# Random samples

You want to know how tall people are, on average. You can't measure everybody. So you measure 100 people and take their average. How far is that from the truth? Would 200 people make it twice as good?

All of machine learning asks this question. A network never sees all pictures in the world, only a **sample** of them. In this stage you'll learn what a sample tells you, and what it doesn't. To find out, you need something where you know the truth. A die is perfect for that.

## Chance from a computer

A computer can't do anything by chance. It works out a long row of numbers that look like it. The row begins at a **seed**, and the same seed always gives the same row. You know this from [Seeded randomness](/guide/chance-and-computer-riders/39-seeded-randomness). For experiments, that's an advantage: you can repeat them exactly.

What you get is a number from 0 up to 1, and all are equally likely. That's called **uniform**. Everything else is made from it:

- **Yes or no.** Say yes if the number is below 0.3. That happens in 30% of all cases.
- **A die.** Cut the way from 0 to 1 into six equal pieces. The piece the number falls into is the face.
- **The bell curve.** Take a random direction all round and a distance. The place it leads to belongs to a round cloud. How far to the right it lies is a number from the [bell curve](/ai/maths-for-ai/07-integrals#chance-as-an-area).

<play-throws />

After 10 throws, you can't say much about a die. After a million, everything fits:

```text
throws       1      2      3      4      5      6
     10   0.0%  30.0%  30.0%   0.0%  30.0%  10.0%
    100  18.0%  18.0%  13.0%  17.0%  13.0%  21.0%
   1000  16.7%  17.4%  16.6%  16.8%  17.1%  15.4%
1000000  16.7%  16.7%  16.7%  16.7%  16.6%  16.6%
```

## Averages settle down

A single throw is anything from 1 to 6. Now throw again and again, and write down the average so far. The true value is

$$
\frac{1 + 2 + 3 + 4 + 5 + 6}{6} = 3.5
$$

It's called the **expected value**, although no die ever shows 3.5. It's the average you get in the end.

<play-settle />

At first the averages jump about wildly. Then they get calmer and come together. This is the **law of large numbers**.

But careful: chance doesn't make up for anything. After five sixes in a row, the next throw isn't "due" for a 1. The die has no memory. The five sixes just count for less and less among all the throws that follow.

## How fast?

You know a measure for how far numbers lie from their mean: the [standard deviation](/projects/neural-network/07-tables#the-mathematics-describing-numbers). It's the square root of the average squared distance. For one die:

$$
\sqrt{\frac{2.5^2 + 1.5^2 + 0.5^2 + 0.5^2 + 1.5^2 + 2.5^2}{6}} = \sqrt{2.917} = 1.708
$$

Now make 20,000 averages of 4 dice each. How far do **they** lie from 3.5? And with 16 dice, or 64?

```text
20,000 averages,       standard    1.710 /
dice in each one      deviation    sqrt(dice)
               1          1.703         1.710
               4          0.848         0.855
              16          0.427         0.428
              64          0.212         0.214
             256          0.106         0.107
```

With **four times** as many dice, the averages lie only **half** as far apart. That's the most important formula in this step:

$$
\text{standard deviation of the average} = \frac{\text{standard deviation of one}}{\sqrt{n}}
$$

Where does the root come from? Add up the throws, and their squared distances add up: the variance of a sum of $n$ throws is $n$ times as large, because highs and lows fall together only by chance. So the standard deviation of the sum is $\sqrt{n}$ times as large. For the average, you divide by $n$, and $\frac{\sqrt{n}}{n}$ is $\frac{1}{\sqrt{n}}$.

So it gets better, but ever more slowly. For one more correct digit, you need **100 times** as much data. That's why data is so valuable, and why the last bit of a network's accuracy is so expensive.

In all this, the throws mustn't depend on each other. If you measure the same person 100 times, you know a lot about that person and nothing about the others.

## Why the bell turns up

What do the averages look like? With one die, every face is equally likely, and the picture is flat. With two, it's a triangle: there's only one way to get 1 on average, but six ways to get 3.5. And with more:

<play-average />

It becomes a bell curve. Not just with dice: averages of almost anything end up there, if there are enough of them and they don't depend on each other. It's called the **central limit theorem**. That's why the bell turns up wherever many small things come together.

Now both facts fit together. An average has a bell around the truth, and you know how wide it is. And from the last step, you know that 95% of a bell lies within 2 standard deviations. So with 100 dice, the average is almost always between 3.16 and 3.84.

It isn't true for everything. If a single value can outweigh all the others together, as with the wealth of people, it takes very long, and in extreme cases it never happens.

::: tip Try it
You ask 400 people a yes-or-no question, and 50% say yes. The standard deviation of a single answer is 0.5. How far off may the 50% be? And how many people do you need for half of that?
:::

## In the project

There's one function for each kind of chance, and all of them begin with `uniform`:

<<< @/code/projects/ai/steps/08-random-samples/src/sample.zig#draw

Each gets `std.Random` from outside. So the caller decides about the seed, and the tests always see the same numbers. A `Draw` is any function that gives a number by chance, and `averages` works with all of them:

<<< @/code/projects/ai/steps/08-random-samples/src/sample.zig#average

```sh
zig build run -- dice     # throw a die, and watch the shares
zig build run -- settle   # three rows of throws, and their averages
zig build run -- bells    # averages of 1, 2, 4 and 8 dice
```

The animations take a new seed each time, so you never see the same one twice:

<<< @/code/projects/ai/steps/08-random-samples/src/main.zig#settle

How do you test something that depends on chance? With a fixed seed, and with a tolerance that you've worked out before. Among 60,000 throws, there should be 10,000 of each face. The standard deviation is about 91, so 400 is more than 4 of them:

<<< @/code/projects/ai/steps/08-random-samples/src/sample.zig#test

`sample.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/08-random-samples`.

::: code-group
<<< @/code/projects/ai/steps/08-random-samples/src/sample.zig [sample.zig]
<<< @/code/projects/ai/steps/08-random-samples/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/statistics/08-random-samples) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
