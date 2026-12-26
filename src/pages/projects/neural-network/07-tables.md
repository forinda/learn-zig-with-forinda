---
title: "Tables, as in pandas"
description: "A table type of your own: CSV into typed columns, keeping rows, sorting, grouping, and describing data with a mean, a median and a standard deviation, each next to its pandas."
group: "A neural network"
order: 7
step: 07-tables
---

# Tables, as in pandas

A model learns whatever its data says, mistakes included. So before training anything, look at the data: how much is
there, what's typical, what's missing, what's strange. Python programmers do it with **pandas**. Here you write the
part of it that looking needs.

The data is twelve results from a race, as CSV:

```text
rider,team,stage,watts,km
Achieng,Lake,1,280,142.5
Barasa,Rift,1,310,142.5
…
```

## Columns, not rows

You could store a table as a list of rows, each a struct. Pandas does the opposite, and so does this: it stores
**columns**, each a slice of one type.

<<< @/code/projects/neuro/steps/07-tables/src/table.zig#table

Questions about data are nearly always about a column: the mean of the watts, the largest distance. A column's values
lie side by side in memory, so reading one is quick, and doesn't touch the others
([Data-oriented design](/guide/shipping/66-data-oriented-design)). And a column is a
[tagged union](/guide/structure/13-tagged-unions): numbers or text, never a mixture.

## Reading CSV

A CSV file doesn't say what type anything is. `parse` collects each column's text first, then tries to read every
value as a number. If all of them are, the column is numbers; if one isn't, it stays text. That's what `pd.read_csv`
does:

<<< @/code/projects/neuro/steps/07-tables/src/table.zig#parse

A row with too few or too many values is an error, not a guess. And the text isn't copied: the slices point into
`csv`, which has to live as long as the table, as the comment says.

This reads plain CSV. Real files have commas inside quotes, and that's the exercise.

## The mathematics: describing numbers

Twelve numbers are too many to keep in mind, so describe them with a few.

The **mean** is the total divided by how many: 3,360 / 12 = 280 watts. The **median** is the middle one when they're
sorted (with an even count, halfway between the middle two): 272.5. If one rider's meter broke and wrote 9,000, the
mean would jump to over 1,000 and the median would barely move. When the two are far apart, look for something strange.

How far are the numbers from the mean? Averaging the distances themselves gives 0, always: the ones above cancel the
ones below. Square them first and nothing cancels. The average of the squares is the **variance**, and its square root,
back in watts, is the **standard deviation**:

```text
distances from 280     0   30   15  -30   25   65   70  -15  -40  -55  -20  -45
squared                0  900  225  900  625 4225 4900  225 1600 3025  400 2025     total 19050

variance            =  19050 / 11  = 1731.8
standard deviation  =  √1731.8     = 41.6 watts
```

Why divide by 11, not 12? The mean came from the same twelve numbers, so it sits in the middle of them, a little closer than the true mean would
be. The squares come out slightly small, and dividing by `n - 1` makes up for it. Pandas divides by
`n - 1`; NumPy's `np.std` divides by `n` unless you ask. Two tools that "disagree" about a standard deviation often
disagree about this.

<<< @/code/projects/neuro/steps/07-tables/src/table.zig#summary

```text
watts: 12 values, mean 280.0, spread 41.6, min 225, median 272.5, max 350
```

`results["watts"].describe()` in pandas says the same: 280.00000, 41.61512, 225, 272.5, 350.

## Keeping rows, and sorting

Filtering and sorting look like two features. Both are one: a list of row numbers. To keep some rows, list the ones to
keep. To sort, list them all in a new order. `take` builds a table from any such list:

<<< @/code/projects/neuro/steps/07-tables/src/table.zig#take

<<< @/code/projects/neuro/steps/07-tables/src/table.zig#where

```text
above 300 W, strongest first
rider    team     stage    watts    km
Chebet   Rift     2.0      350.0    98.0
Barasa   Rift     2.0      345.0    98.0
Barasa   Rift     1.0      310.0    142.5
Achieng  Lake     2.0      305.0    98.0
```

In pandas: `results[results["watts"] > 300].sort_values("watts", ascending=False)`. `std.mem.sort` is
[stable](/guide/data-structures/24-sorting), so equal rows keep their order.

## Groups

"The mean watts of each team" is **group by**: split the rows by a key, and summarise each part. One pass is enough,
with a [hash map](/guide/memory/20-hash-maps) from the key to a running count and total:

<<< @/code/projects/neuro/steps/07-tables/src/table.zig#group

An *array* hash map keeps its keys in the order they arrived, so the output doesn't shuffle from run to run.

```text
mean watts by team                      results.groupby("team")["watts"].mean()
Lake     275.0 from 3 rows
Rift     297.5 from 6 rows
Coast    250.0 from 3 rows
```

The count is there on purpose. A mean from three rows is a much weaker claim than one from three thousand.

| pandas | Here |
|---|---|
| `pd.read_csv(…)` | `Table.parse(arena, csv)` |
| `t["watts"]` | `try t.numbers("watts")` |
| `t["watts"].describe()` | `summary(arena, watts)` |
| `t[t["watts"] > 300]` | `t.take(arena, try where(arena, watts, .gt, 300))` |
| `t.sort_values("watts", ascending=False)` | `t.take(arena, try descending(arena, watts))` |
| `t.groupby("team")["watts"].mean()` | `groupBy(arena, teams, watts)`, then `mean()` |

::: tip Try it
Which stage was ridden hardest? Group by stage instead of team. What stops you, and what's the smallest change that
fixes it?
:::

## In the project

`main` reads the results, built into the program with `@embedFile`, and asks the three questions:

<<< @/code/projects/neuro/steps/07-tables/src/main.zig#demo

<<< @/code/projects/neuro/steps/07-tables/src/table.zig#test

The project's files:

::: code-group
<<< @/code/projects/neuro/steps/07-tables/src/table.zig [table.zig]
<<< @/code/projects/neuro/steps/07-tables/src/results.csv [results.csv]
<<< @/code/projects/neuro/steps/07-tables/src/main.zig [main.zig]
<<< @/code/projects/neuro/steps/07-tables/build.zig [build.zig]
<<< @/code/projects/neuro/steps/07-tables/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/neural-network/07-tables) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
