---
title: "Trees and forests"
description: "A model that asks one yes-or-no question after another, how it finds the best question, why it overfits, and how many bad trees make one good forest."
group: "Learning from data"
order: 5
step: 16-trees-and-forests
---

# Trees and forests

All models so far multiply inputs by weights and add them up. This one doesn't. It asks questions, as a doctor would. Do you have a fever? Yes. Above 39 degrees? No. Does your throat hurt? After a few questions, there's an answer.

Such a **tree** has no weights, no slopes and no rate. And yet, for data in tables, forests of trees are one of the best choices to this day.

## A good question

Each question looks at one input and one edge: is it below 0.35? That cuts the rows into two groups. A good question makes groups that are as **pure** as possible: nearly all yes on one side, nearly all no on the other.

How do you measure that? Take a group with a share $p$ of yes. Draw a row from it, and then another one. How likely is it that they're different? First yes and then no, or the other way round:

$$
2 \, p \, (1 - p)
$$

A group that's half and half gives 0.5, and a pure one gives 0. This is the **Gini impurity**. For a question, take the average of both groups, where the larger group counts for more.

Four rows, with the values 1, 2, 6 and 8 and the answers no, no, yes, yes. Cut between 1 and 2: on the left is one no, pure, 0. On the right are one no and two yes, $2 \times \frac{2}{3} \times \frac{1}{3} = 0.44$. On average, that's $\frac{1 \times 0 + 3 \times 0.44}{4} = 0.33$. Cut between 2 and 6: both sides are pure, 0. That's the best question.

<play-question />

And how do you find it? By trying them all. Between two neighbouring values, it doesn't matter where the edge is. So with 300 rows and two inputs, there are at most 598 different questions. That's nothing for a computer.

## A tree

Now you have two groups. Do the same with each of them, and with the groups that come out of that, and so on. Stop when a group is pure, or when you've asked enough questions in a row. What's left at the end is a **leaf**, and its answer is the share of yes in it.

<play-tree />

A line only ever cuts its own box. That's why a tree can do things that no straight border can, such as both half moons here.

```text
questions   leaves   on what it learned   on others
        1        2                82.7%       80.9%
        2        4                90.0%       87.8%
        3        6                90.0%       87.8%
        4       10                91.7%       86.8%
        5       16                96.7%       88.6%
        7       24                98.3%       87.9%
       10       29                99.3%       87.7%
      100       32               100.0%       87.8%
```

You've seen this picture in [Overfitting](/ai/learning-from-data/15-overfitting). With enough questions, a tree is right about every row it knows. It cuts out little boxes for single points. On others, it stopped getting better long before.

You can read a small tree. Print it, and anybody can follow why it said no. That matters if it's about a loan, or about a diagnosis. With a network, it isn't possible like this.

## Many trees

Change a few rows, and the first question may be another one. Then everything below it is different too. So trees have a high variance. That sounds bad, but it can be put to use.

In [Random samples](/ai/statistics/08-random-samples), you saw that the average of many throws varies far less than a single one. So grow many trees, and let them vote. But they mustn't all be the same, or the vote is worthless. Two tricks make them different:

- Each tree gets **its own draw of the rows**: 300 out of the 300, but with replacement. So some rows are in it twice, and others not at all. You know this from [the bootstrap](/ai/statistics/11-tests-and-confidence).
- Each question may only look at **some of the inputs**, drawn by chance.

That's a **random forest**.

<play-forest />

```text
one tree of the forest, on average: 86.4%
trees   on others
    1       86.9%
    3       89.6%
   10       89.5%
   30       90.3%
  100       90.0%
  200       90.3%
```

A single tree of the forest is worse than the ones above, since it has learned from a worse table and could only ask half of all questions. But together they reach 90.3%, more than any tree in the first table. The mistakes of single trees point in all directions and cancel each other out. What they have in common remains.

More trees don't do any harm. It only takes longer. But after 30, there's hardly anything left to gain, because even different trees still make some mistakes together.

## When to take which

With these moons, 15 nearest neighbours are a little better than the forest. But watch what happens if somebody writes one of the inputs in millimetres instead of metres:

```text
      as they are: forest 90.3%, 15 neighbours 91.5%
 one input x 1000: forest 90.3%, 15 neighbours 69.7%
```

The neighbours now only see that one input. The forest doesn't care at all. It only asks what's larger and what's smaller, and that's still the same. So you don't have to scale anything, one wild value can't bend anything, and an input that says nothing just isn't asked about.

- **Data in a table**, with columns that mean different things: try a forest first. Its big sister, where each new tree corrects the mistakes of all those before it, is called **gradient boosting**, and it wins many competitions.
- **Pictures, sound and text**: take a network. A single pixel tells you nothing, so "is pixel 312 brighter than 90?" isn't a good question. There, you first have to learn what to ask about.

And neither can go beyond what it knows. If you ask a tree about something far outside, it gives the answer of the outermost box.

::: tip Try it
In the first figure, find the best edge by hand, for both inputs. Which of the two would the tree ask about first?
:::

## In the project

First, the measure and the best question. The rows are sorted by one input, and then the edge moves from the left to the right. Only one row changes sides each time, so there's no need to count again:

<<< @/code/projects/ai/steps/16-trees-and-forests/src/tree.zig#gini

<<< @/code/projects/ai/steps/16-trees-and-forests/src/tree.zig#question

The tree is a list of nodes, and each one knows the places of its two branches. `grow` calls itself for both groups:

<<< @/code/projects/ai/steps/16-trees-and-forests/src/tree.zig#tree

After that, the forest is just a loop:

<<< @/code/projects/ai/steps/16-trees-and-forests/src/tree.zig#forest

```sh
zig build run -- edge     # one question, and how mixed both sides are
zig build run -- grow     # a tree with more and more questions
zig build run -- forest   # more and more trees vote
```

<<< @/code/projects/ai/steps/16-trees-and-forests/src/main.zig#forest-mode

The last test is the promise of this page, on 1000 rows that no tree has seen:

<<< @/code/projects/ai/steps/16-trees-and-forests/src/tree.zig#test

`tree.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/16-trees-and-forests`.

::: code-group
<<< @/code/projects/ai/steps/16-trees-and-forests/src/tree.zig [tree.zig]
<<< @/code/projects/ai/steps/16-trees-and-forests/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/learning-from-data/16-trees-and-forests) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
