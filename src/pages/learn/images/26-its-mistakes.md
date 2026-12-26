---
title: "Its mistakes"
description: "Check your understanding of who gets mixed up with whom, what being sure means, and how to find out where a network looks."
group: "Images"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 60
step: 26-its-mistakes
competency: "I can find out what a network gets wrong and where it looks, and let it name what is in a picture of my own"
---

# Its mistakes

**Read first:** [Its mistakes](/ai/images/26-its-mistakes) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz In a confusion matrix, the row is what a photo shows, and the column what the network says. What does the sum of a **column** tell you?
- [ ] How many photos of that thing there are
- [x] How often the network says that thing, right or wrong
- [ ] How many mistakes it makes
- [ ] Nothing

The sum of the row is the number of photos. A network that says "cat" all the time has a full column, and finds every cat.
:::

::: quiz You show the network a photo of a banana. What does it say?
- [ ] That it's none of the ten things
- [ ] 10% for each
- [x] One of the ten things, and it may be very sure
- [ ] It stops with an error

The probabilities of the ten always add up to 1. There's no place for "none of these".
:::

::: quiz You cover the ship with a grey square, and the probability stays the same. When you cover the water, it falls to a third. What did the network learn?
- [ ] What a ship looks like
- [x] That things on water are mostly ships
- [ ] Nothing at all
- [ ] That grey squares are ships

It's often right with that. But a ship in a dock would be a problem, and so would a plane over the sea.
:::

::: quiz Your photo has 3000 × 4000 pixels. Why is each new pixel an average, and not simply one from the photo?
- [ ] It's faster
- [ ] The colours would be wrong otherwise
- [x] A single one could be a speck by chance, and thin lines would come and go
- [ ] The network only knows averages

You know this from sampling: if you take too few points of something that changes fast, you see things that aren't there.
:::

## Predict

```zig
var confusion: Confusion = .{};
for ([_][2]usize{ .{ 0, 0 }, .{ 0, 0 }, .{ 0, 8 }, .{ 8, 8 }, .{ 8, 0 }, .{ 2, 0 } }) |one| confusion.add(one[0], one[1]);
const found = confusion.recall(0);
const right = confusion.precision(0);
```

::: quiz What are `found` and `right`? (0 is a plane, 2 a bird, 8 a ship.)
- [ ] 1/2 and 2/3
- [x] 2/3 and 1/2
- [ ] 2/3 and 2/3
- [ ] 1/3 and 1/2

There are three planes, and it found two of them. It said "plane" four times, and two of those were right.
:::

## Fix it

```zig
for (&sums, image.pixels[3 * ((top + y) * image.high + left + x) ..][0..3]) |*sum, v| sum.* += v;
```

```text
error: 'own.test.the middle of a wide picture, as an average' failed:
       expected 100, found 178
```

::: quiz What's wrong?
- [ ] `top` and `left` are swapped
- [x] A row is `image.wide` pixels long, not `image.high`
- [ ] It has to be `4 *`
- [ ] The sum is too large for a `usize`

With a square picture, you'd never notice. That's why the test takes one that's twice as wide as it is high.
:::

## Build it

### Exercise

Build the step: the confusion matrix, the list of the worst mistakes, the grey square, and the reader for your own pictures.

Then take ten photos with your phone, one of each kind, as far as you can find them. (Toys and pictures in books count.) Write down what you expect, and then what the network says. Try each photo in three ways: as it is, with the thing larger, and in front of an empty wall.

Tests first: the recall of a thing that never appears is 0, and not an error. A picture of 32 × 32 comes out of `small` exactly as it was. And a square over a place that doesn't matter changes nothing. Then look at your ten photos: which mistakes would you have made too? And which ones come from the background?

```sh
zig build test --summary all
```

## Stretch

Teach it to say "I don't know". If it's less sure than a line, it doesn't answer. Try lines from 0.3 to 0.95. For each one, count how many photos still get an answer, and how many of those answers are right. Draw both as a curve. Where would you put the line for a program that sorts holiday photos, and where for a car that drives by itself?
