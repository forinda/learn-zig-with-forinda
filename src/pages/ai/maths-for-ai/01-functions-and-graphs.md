---
title: "Functions and graphs"
description: "What a function is, how to read its graph, the straight line and the square, where e comes from, and the logarithm that undoes it and turns multiplying into adding."
group: "Maths for AI"
order: 1
step: 01-functions-and-graphs
---

# Functions and graphs

A program that names what's in a photo, or writes the next word of a story, looks like magic. Inside, it's a **function**: numbers go in, sums are done with them, and numbers come out. Whoever wants to build one has to know functions well, so that's where we begin.

This section, **AI from scratch**, goes all the way: first the maths, then statistics, learning, networks, images, words, and in the end a language model of your own. All of it is in Zig, with no library, and every formula is worked out with numbers you can check on paper. You need [functions](/guide/basics/07-functions) and [structs](/guide/structure/10-structs), nothing more.

## One number in, one number out

A function in maths is what it is in Zig: something goes in, something comes out. The same thing in always gives the same thing out. Take "double it and add 1":

$$
f(x) = 2x + 1
$$

Read it as "f of x is 2 times x plus 1". The $x$ is the number that goes in. Put in 3, and it's 2 times 3 plus 1. That's 7, so $f(3) = 7$. The number that comes out is often called $y$.

You can make a table of a few of them:

| x | −2 | −1 | 0 | 1 | 2 | 3 |
|---|---|---|---|---|---|---|
| y | −3 | −1 | 1 | 3 | 5 | 7 |

Now put a dot on squared paper for each pair: x to the right, y up. Do this for all the numbers in between as well, and the dots run into a line. That's the **graph** of the function. It shows all answers at once.

To read a graph, start at x on the level line, go up or down until you meet it, and then across to y:

<play-function />

These four functions are nearly all you need for a neural network. Let's take them one at a time.

## The straight line

$$
y = wx + b
$$

Two numbers make the line. $b$ is where it starts: the y when x is 0. And $w$ says how steep it is: **if x goes up by 1, y goes up by w**. It doesn't matter where on the line you are. That's what makes it straight.

With a negative $w$ it goes down. With $w = 0$ it's level: then x makes no difference at all.

<play-stairs />

They're called $w$ and $b$ here because in a neural network $w$ is a **weight** and $b$ a **bias**. Learning means to find good values for them.

## The square

$$
y = x^2
$$

$x^2$ is $x \times x$. The graph is a bowl. In the middle, at 0, it's almost level, and the further out you go, the steeper it gets: from 1 to 2, y goes up by 3, and from 2 to 3 it goes up by 5.

On the left it's the same as on the right, because $(-2) \times (-2)$ is 4 as well. So a square never comes out below 0. That's handy for mistakes: 2 too many and 2 too few are equally bad, and a big mistake counts for much more than a small one. When a program learns, it will look for the bottom of such a bowl.

## Growing by its own size

You have 1 euro, and a very kind bank gives you 100% interest a year. After one year you have 2.

What if it pays half of that after six months, and the other half at the end? After six months you have 1.50. The second half is 50% of **that**, so 0.75, and you end with 2.25. That's more, because the interest has earned interest.

Every month: 1/12 twelve times, and it's 2.613. Every day: 2.715. It does get more, but less and less:

<play-growth />

It never gets past one certain number. That it settles at all, rather than creeping up for ever, is the part this
page asks you to watch rather than proves: each extra split adds less than the one before, and they shrink fast
enough that the whole pile stays under a bound. That number is called **e**, and it's about 2.71828. It's what 1 becomes in one round, if it grows by its own size all the time:

$$
\left(1 + \frac{1}{n}\right)^n \to e \quad \text{as } n \text{ gets larger and larger}
$$

After two rounds it's $e \times e = e^2$, about 7.389. After half a round it's $e^{0.5}$, about 1.649. So there's an answer for every x, and that's the function $e^x$. In Zig it's `@exp(x)`. Three things about it matter later:

- **It's always above 0.** Backwards in time, for negative x, it gets smaller and smaller, but never 0. $e^{-1}$ is $1 / e$, about 0.368.
- **$e^0$ is 1.** No time has passed, so nothing has grown.
- **Adding to x multiplies y.** Two rounds and then three are five rounds: $e^2 \times e^3 = e^{5}$.

A network uses it to turn any numbers, also negative ones, into something you can read as chances.

## There and back

How long does it take until 1 has become 5? That's the question the other way round: you know y, and look for x. The function that answers it is the **logarithm**, written $\ln$:

$$
\ln(e^x) = x \qquad \ln 5 \approx 1.609, \text{ because } e^{1.609} \approx 5
$$

In Zig it's `@log(x)`. It undoes `@exp`, as minus undoes plus. If two functions undo each other, x and y have changed places, and so one graph is the other one's mirror image:

<play-back />

What you know about $e^x$ now gives you the same about $\ln$, the other way round:

- $e^x$ is never 0 or below, so **there's no ln of 0 or of a negative number**. In Zig, `@log(0.0)` is `-inf`, and `@log(-1.0)` is `nan`, "not a number".
- $e^0 = 1$, so $\ln 1 = 0$. Below 1, the logarithm is negative.
- Adding became multiplying. So here **multiplying becomes adding**:

$$
\ln(a \times b) = \ln a + \ln b
$$

Before there were calculators, people did their multiplying with this. They put the numbers on a ruler, each one at its logarithm. Then you only lay two lengths end to end:

<play-ruler />

## Why a network needs it

A language model gives each word a chance. The chance that it gets a whole text right is all of these multiplied. Take 200 words, each with a chance of 0.5, and multiply that in an `f32`:

<<< @/code/projects/ai/steps/01-functions-and-graphs/src/main.zig#product

```text
200 times 0.5, multiplied: 0
their logarithms, added:   -138.63
```

It's not really 0. But the smallest number above 0 in an `f32` is $2^{-149}$, so after 150 halvings nothing is left. The logarithms are ordinary numbers, and you add them. That's why you'll meet $\ln$ in nearly every formula about learning.

::: tip Try it
$\ln 2$ is about 0.693, and $\ln 3$ about 1.099. Without a calculator: what are $\ln 6$, $\ln 9$ and $\ln \frac{1}{2}$? For the last one, think of what $2 \times \frac{1}{2}$ is.
:::

## In the project

A new program, `ai`, begins here. The first two functions are one line each:

<<< @/code/projects/ai/steps/01-functions-and-graphs/src/functions.zig#line

Growing is a loop. In every part, the amount gets a little of itself on top:

<<< @/code/projects/ai/steps/01-functions-and-graphs/src/functions.zig#grow

For the logarithm, we write our own, to see that it's no magic. We're looking for the power that turns e into x. A higher power always gives more, so try one in the middle: too little? Then it's in the upper half. After 64 halvings there's no room left between the two:

<<< @/code/projects/ai/steps/01-functions-and-graphs/src/functions.zig#ln

`@log` does it much faster, and the test compares the two.

And a plotter. For each column of characters it works out x, asks the function for y, and puts a star there. If the graph is steep, there would be holes between the columns, so it looks at 32 places in each:

<<< @/code/projects/ai/steps/01-functions-and-graphs/src/plot.zig#plot

`function: *const fn (f64) f64` is a **pointer to a function**. So `graph` can draw any function you give it, as long as one number goes in and one comes out.

```text
$ zig build run
  x   2x + 1    x^2      e^x     ln x
 -2       -3      4    0.135      nan
 -1       -1      1    0.368      nan
  0        1      0    1.000      nan
  1        3      1    2.718    0.000
  2        5      4    7.389    0.693
  3        7      9   20.086    1.099

y = e^x
                        |       *
                        |      **
                        |     **
                        |    **
                        |  ***
                        |***
                      ****
                ******* |
*****************-------+------------------------
                        |
                        |
                        |
                        |
                        |
                        |
                        |
                        |

parts    1 has become
      1  2.000000
      2  2.250000
      4  2.441406
     12  2.613035
    365  2.714567
1000000  2.718280
```

It prints the other three graphs too. And each of the figures above also runs in your terminal, until you press Ctrl+C:

```sh
zig build run -- walk     # a point goes along all four graphs
zig build run -- stairs   # one to the right, w up
zig build run -- grow     # 1 part, 2 parts, 3 parts, up to 40
zig build run -- undo     # up to e^x, and back with ln
zig build run -- rule     # two rulers that multiply
```

<<< @/code/projects/ai/steps/01-functions-and-graphs/src/main.zig#undo

<<< @/code/projects/ai/steps/01-functions-and-graphs/src/functions.zig#test

The project's files, all of them in `code/projects/ai/steps/01-functions-and-graphs`:

::: code-group
<<< @/code/projects/ai/steps/01-functions-and-graphs/src/functions.zig [functions.zig]
<<< @/code/projects/ai/steps/01-functions-and-graphs/src/plot.zig [plot.zig]
<<< @/code/projects/ai/steps/01-functions-and-graphs/src/main.zig [main.zig]
<<< @/code/projects/ai/steps/01-functions-and-graphs/build.zig [build.zig]
<<< @/code/projects/ai/steps/01-functions-and-graphs/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/maths-for-ai/01-functions-and-graphs) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.

After that, the straight line learns to decide: [A neuron](/projects/neural-network/01-a-neuron) takes many numbers instead of one, each with its own weight. Then go on here with [Derivatives](/ai/maths-for-ai/02-derivatives).
:::
