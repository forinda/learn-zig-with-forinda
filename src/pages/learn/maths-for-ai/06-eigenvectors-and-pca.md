---
title: "Eigenvectors and PCA"
description: "Check your understanding of directions that only stretch, power iteration, covariance, and the best view of data with many numbers."
group: "Maths for AI"
order: 6
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 06-eigenvectors-and-pca
competency: "I can find the directions in which data differs most, and look at many dimensions in a flat picture"
---

# Eigenvectors and PCA

**Read first:** [Eigenvectors and PCA](/ai/maths-for-ai/06-eigenvectors-and-pca) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz A matrix moves 2, 3 to 8, 12. What do you know?
- [ ] 2, 3 is an eigenvector, with the eigenvalue 6
- [x] 2, 3 is an eigenvector, with the eigenvalue 4
- [ ] 8, 12 has the eigenvalue 2
- [ ] Nothing, without the matrix

8, 12 is 4 times 2, 3. So the arrow keeps its direction and gets 4 times as long.
:::

::: quiz A matrix has the eigenvalues 5 and 4. Another one has 5 and 1. With which does power iteration arrive sooner?
- [ ] With the first
- [x] With the second
- [ ] Both take equally long
- [ ] With neither

What counts is how much faster the strongest grows than the next one: 5 to 1 in each step, or only 5 to 4.
:::

::: quiz What is on the diagonal of a covariance matrix?
- [ ] Always 1
- [ ] The eigenvalues
- [x] How much each column differs on its own
- [ ] The middle of each column

There a column is multiplied with itself, so it's the average of its squared distances from the middle.
:::

::: quiz In a PCA picture that holds 30% of the spread, two points lie together. Are they alike?
- [ ] Yes, that's what the picture is for
- [ ] No, never
- [x] You can't tell, since 70% of what makes points different isn't in it
- [ ] Only if they're close to the middle

Points that lie far apart in it really are far apart. But those that lie together may differ in what's been left out.
:::

## Predict

```zig
const m: Matrix(2, 2) = .{ .numbers = .{ .{ 3, 0 }, .{ 0, 7 } } };
const pair = strongest(2, m);
```

::: quiz What are `pair.stretch` and `pair.direction`, rounded?
- [ ] 3, and 1, 0
- [x] 7, and 0, 1
- [ ] 10, and 0.71, 0.71
- [ ] 7, and 1, 0

x gets 3 times as large and y 7 times. So any arrow swings to y.
:::

## Fix it

`covariance` runs, and on the cloud around 0, 0 it's right as well:

```zig
for (rows) |row| for (&out.numbers, row) |*sums, a| {
    for (sums, row) |*sum, b| sum.* += a * b / @as(f64, @floatFromInt(rows.len));
};
```

```text
error: 'eigen.test.points along a slanted line, far from 0, 0' failed:
       actual -3.009389057046483, not within absolute tolerance 0.001 of expected 0.5
```

::: quiz What did it find instead?
- [ ] The second strongest direction
- [ ] Rounding errors
- [x] Nearly the direction from 0, 0 to the middle of the cloud
- [ ] A direction by chance

The cloud lies around 100, -300, and there 3 down go with each 1 to the right. Without taking the middle away, being far from 0, 0 looks like the largest difference of all: `(a - ca) * (b - cb)`.
:::

## Build it

### Exercise

Build the step: power iteration, the second direction, the covariance, and the picture of the words.

Then go the way back. From the 8 numbers of a word, PCA makes 2. With `middle + x * first + y * second` you get 8 numbers again, but not quite the same ones. Write `squeeze` and `unsqueeze` for any number of directions.

Tests first: with all 8 directions, each word comes back exactly. With 2, the average squared distance between a word and its copy is exactly what the other six directions have together: about 0.265. Which word suffers most? And how many directions do you need so that 95% of the spread is kept?

If you'd like more: pictures are data as well. Draw 200 small ones, 8 × 8 pixels each, with a bar at a place by chance, upright or lying down. So each picture is 64 numbers. What do the strongest directions look like, if you draw them as pictures themselves? And how many do you need until you recognize the bars again?

```sh
zig build test --summary all
```
