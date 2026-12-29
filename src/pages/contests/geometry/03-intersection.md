---
title: "Do two segments cross?"
description: "Four cross products answer it in three lines, and are wrong. The collinear cases are the whole step: a problem has an opinion about every one of the five ways two segments can meet."
group: "Geometry"
order: 3
step: 51-intersection
level: "standard"
---

# Do two segments cross?

The clean case is four cross products: the endpoints of each segment must fall on opposite sides of the other
segment's line. Three lines of code, and wrong — because it answers a slightly different question than the one
asked whenever anything is collinear.

**The collinear cases are the whole step.**

<<< @/code/projects/contests/steps/51-intersection/src/intersect.zig#proper

```text
every way two segments can meet
                                  case   four signs   shared points
                     a proper crossing   +-+-         one
               touching at an endpoint   +-00         one
              an endpoint on the middle   -+0-         one
                 collinear, overlapping   0000         a whole stretch
                   collinear, one point   0000         one
                       collinear, apart   0000         none
                        parallel, apart   --++         none
            lines cross, segments short   --+-         none
```

The first row is the only one where all four signs are non-zero and the two pairs disagree. **Every other row has
a zero or fails to disagree**, and the table is the argument for why the four `onSegment` checks are not corner
cases bolted on afterwards — they are four more of the ways two segments meet.

Rows 4, 5 and 6 share the same four signs (`0000`) and have three different answers. No sign test can
distinguish them. And rows 7 and 8 are the other half of the lesson: all four signs non-zero, the pairs failing
to disagree, and no meeting. Non-zero signs are not enough either.

## A bool throws away an answer

<<< @/code/projects/contests/steps/51-intersection/src/intersect.zig#kind

```text
how many points two segments share
        crossing   1
     overlapping   infinitely many
       identical   infinitely many
```

"How many points do these segments share" has the answers 0, 1 and infinity. A function returning a bool has
thrown the third one away before you have read the statement, and deciding what the answer means is part of
writing the predicate.

The collinear-and-overlapping case is the one to get right, and the test is the bounding boxes: two collinear
segments overlap in more than a point exactly when their projections onto **both** axes overlap in more than a
point.

## Counting pairs

```text
counting intersecting pairs among random segments
      segments            pairs   intersecting            time
           500           124750             91          1.3 ms
          1000           499500            301          5.1 ms
          2000          1999000           1203         20.8 ms
          4000          7998000           4767         84.8 ms
```

Every pair tested, which is the honest thing to do when $n$ is small. At 4,000 segments that is 8 million tests
and the time quadruples with $n$ as it must.

[Step 53's sweep](/contests/geometry/05-sweep) answers "do **any** two cross" in $O(n \log n)$ — a different
question, and noticing which one a problem asks is worth more than either algorithm.

## In the project

The eight cases above are a table in the test, and each is checked **four ways**: as given, with the segments
named in the other order, and with each segment's endpoints reversed. A predicate that depends on argument order
is a real bug and an easy one to write.

The cross-test against solving for the parameters in floating point skips the parallel case, with a comment
saying why: the parametric form divides by a determinant that is zero there, so it has nothing to say about
exactly the cases this step is about. That is a fair reference for what it covers and silent on the rest, and
saying so is better than pretending the coverage is complete.

The grid-search test is even more explicit about its limits — it asserts only the direction that is sound, since
finding a shared point proves they intersect while failing to find one does not prove they do not.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/51-intersection/src/intersect.zig [intersect.zig]
<<< @/code/projects/contests/steps/51-intersection/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/geometry/03-intersection) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
