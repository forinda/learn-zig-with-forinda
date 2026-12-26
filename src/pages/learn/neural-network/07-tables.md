---
title: "Tables, as in pandas"
description: "Check your understanding of columns, types from CSV, mean, median and spread, taking rows, and groups."
group: "A neural network"
order: 7
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 07-tables
competency: "I can work with arrays and tables of data without a library"
---

# Tables, as in pandas

**Read first:** [Tables, as in pandas](/projects/neural-network/07-tables) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why does the table store columns, not rows?
- [ ] CSV files are written that way
- [x] Questions are about one column at a time, and its values then lie side by side
- [ ] Rows can't hold text
- [ ] It uses fewer names

And every column has one type, so it can be a plain slice.
:::

::: quiz One value of a thousand is wrong and enormous. Which barely moves?
- [ ] The mean
- [x] The median
- [ ] The standard deviation
- [ ] The maximum

The middle of the sorted values doesn't care how large the largest one is.
:::

::: quiz Why are the distances from the mean squared?
- [ ] To make them larger
- [x] Without it they always add up to 0
- [ ] Because pandas does
- [ ] To get back to watts

Those above cancel those below. The square root at the end is what gets back to watts.
:::

::: quiz How do keeping some rows and sorting share one function?
- [ ] They don't
- [ ] Both change the columns' types
- [x] Both are a list of row numbers, and `take` builds a table from any list
- [ ] Sorting removes rows

`where` lists the rows to keep, `descending` lists all of them in a new order.
:::

## Predict

```zig
const s = try summary(arena, &.{ 4, 1, 3, 2 });
```

::: quiz What is `s.median`?
- [ ] 2
- [ ] 3
- [x] 2.5
- [ ] 1.5

Sorted: 1, 2, 3, 4. With an even count it is halfway between the middle two.
:::

## Fix it

```zig
for (columns, cells) |*column, cell| column.* = try infer(arena, cell.items);
// ... further down in the same struct
fn column(t: Table, name: []const u8) Error!Column {
```

```text
src/table.zig:40:32: error: capture shadows declaration of 'column'
        for (columns, cells) |*column, cell| column.* = try infer(arena, cell.items);
                               ^~~~~~
src/table.zig:66:5: note: declared here
    fn column(t: Table, name: []const u8) Error!Column {
    ^~
```

::: quiz What is Zig objecting to?
- [ ] `column` is a keyword
- [ ] The capture has the wrong type
- [x] Two things in reach have the same name: rename one of them
- [ ] The function must come first

In many languages the inner name would win, silently. (This one is real: it happened while this step was written, and the function became `find`.)
:::

## Build it

### Exercise

Quoted values: in `"Eldoret, Kenya",42` the comma inside the quotes belongs to the value, and `""` inside quotes is one
quote character. Tests first, with a quote that never closes. Which values can still be slices of the file's text, and
which need a copy?

```sh
zig build test --summary all
```
