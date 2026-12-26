---
title: "Data-oriented design"
description: "Check your understanding of cache lines, storing by rider or by field, when the layout matters, and vectors."
group: "Shipping"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 66-data-oriented
competency: "I can measure a program and speed it up where it matters"
---

# Data-oriented design

**Read first:** [Data-oriented design](/guide/shipping/66-data-oriented-design) in the Guide. This lesson checks you understood it.

## Recall

::: quiz Why is "who's in front?" faster over a MultiArrayList than over a []Rider?
- [ ] MultiArrayList uses a faster loop
- [x] It reads only the positions, stored together: every byte of each 64-byte cache line fetched is a position, instead of 8 bytes in 80
- [ ] MultiArrayList sorts the riders
- [ ] []Rider is checked for bounds and MultiArrayList isn't

The work is the same; the bytes fetched from memory aren't.
:::

::: quiz Why does the game's Race keep []Rider?
- [ ] MultiArrayList can't hold structs with slices
- [x] Eight riders are 640 bytes, always in the fastest cache; the measurement showed the layout only matters for much bigger fields, and changing it would touch every function
- [ ] Data-oriented design is only for C
- [ ] It's too late to change

Data-oriented design is choosing by measurement, not always splitting.
:::

::: quiz Why do vectors need the positions stored by field?
- [x] A vector loads several numbers that are next to each other in memory; by rider, the positions are 80 bytes apart
- [ ] Vectors only work on MultiArrayList
- [ ] @Vector needs a slice of structs
- [ ] They don't: the layout doesn't matter to vectors

The two ideas go together: the layout makes the vectors possible.
:::

## Predict

```zig
const V = @Vector(4, f64);
const a: V = .{ 1, 5, 2, 8 };
const b: V = .{ 4, 3, 6, 7 };
const m = @max(a, b);
std.debug.print("{any} {d}\n", .{ m, @reduce(.Max, m) });
```

::: quiz What does it print?
- [ ] { 8 } 8
- [x] { 4, 5, 6, 8 } 8
- [ ] { 1, 3, 2, 7 } 7
- [ ] 8 8

`@max` works on each pair; `@reduce` combines the vector into one value.
:::

## Fix it

```zig
const soa = timeIt(io, calls, indexOfMax, by_field.items(.position));
```

```text
src/layout.zig:73:67: error: enum 'meta.FieldEnum(race.Rider)' has no member named 'position'
```

::: quiz What's wrong?
- [ ] items takes a string
- [x] The field is `position_m`: `items` takes an enum made from Rider's field names, so a wrong name is caught while compiling
- [ ] MultiArrayList can't store f64
- [ ] by_field must be a slice first

`std.meta.FieldEnum(Rider)` has one value per field, made at compile time.
:::

## Build it

### Exercise

The race keeps each rider's fastest km in `splits`. Write a `layout --splits` mode that compares finding the fastest km
of a million riders stored as `[]Split` and as a `MultiArrayList(Split)`, and say from the numbers whether it pays.
Test first: both ways find the same rider.

```sh
zig build test --summary all
```
