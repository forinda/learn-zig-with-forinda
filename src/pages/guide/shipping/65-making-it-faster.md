---
title: "Making it faster"
description: "Fixing what the profile found, a better algorithm before faster code (one random draw instead of thirteen hundred), and using every core for work that splits, without losing a single result."
group: "Shipping"
order: 2
step: 65-faster
---

# Making it faster

The profile named two suspects: the terrain lookup and the random numbers. This page fixes both, measuring each
change, then gives `stats` every core of the machine. Each change has to pass one test besides the speed: the game
must still do exactly what it did.

## One lookup, not two

`race.zig:292` asked for the terrain under a computer rider to choose its plan, and a few lines later the same
terrain was asked for again, to work out its speed. Two binary searches, the same answer. Asked once:

```zig
const terrain = self.course.terrainAt(rider.position_m); // looked up once: the profile found it twice
if (rider.computer) {
    rider.plan = choosePlan(rider.*, terrain, self.course.distance_m - rider.position_m);
    rider.effort = rider.plan.effort();
}
const speed_mps = rider.speedOn(terrain);
```

The benchmark: 90.0 µs a race before, 77.4 µs after, in ReleaseFast. And `zig build stats -- 300` printed exactly the
same counts as before. A change that only speeds things up must leave the output alone, and comparing the output is
the cheapest check there is.

## A better algorithm beats faster code

The random numbers came from one line, asked for every rider, every second:

```zig
happens(r, self.puncture_chance) // a puncture this second? 1 in 20 000
```

Eight riders, about 1300 seconds a race: over ten thousand random numbers a race, nearly all of them answering "no".
The generator could be made faster. Better: ask fewer questions. Instead of "does it happen this second?", ask once
"how many seconds until it happens?".

That has an exact answer from probability. If something has a chance `p` each second, the chance it first happens
after waiting `k` seconds is "no" `k` times, then "yes": `(1 - p)^k × p`. That's called a **geometric
distribution**, and one uniform random number `u` turns into a wait with it: `k = log(u) / log(1 - p)`, rounded
down. Same odds, one draw per puncture instead of one per second:

<<< @/code/steps/65-faster/src/sim/race.zig#seconds-until

Each rider keeps its countdown, `puncture_in_s`, drawn when it's first needed and again after each puncture:

<<< @/code/steps/65-faster/src/sim/race.zig#puncture

`-|` is **saturating subtraction**: it stops at 0 instead of overflowing. A test checks the new draw against the
maths (a 1-in-100 chance waits 99 seconds on average), and the punctures still come at the old rate: 2576 in 5000
races, about one every two races, as before.

The races aren't the same as step 64's, though. The same seed now uses its random numbers differently, so seed 7
gives a different race than it did. It's still true that the same seed gives the same race every time, and that's
the rule that matters; but a change that alters results is one to make on purpose, and say so.

The benchmark, both changes together:

| Mode | Before | After |
|---|---|---|
| ReleaseSafe | 148.7 µs | 70.8 µs |
| ReleaseFast | 90.0 µs | 73.2 µs |

ReleaseSafe gained the most: there the generator wasn't inlined, so every one of those ten thousand draws was a
function call. The profile afterwards: `fill` is down from 31.27% to 0.25%. And ReleaseSafe is now within a few
microseconds of ReleaseFast, which matters when choosing what to ship.

Look for an algorithm that does less before making code that does the same thing faster. The terrain fix saved a
search; the puncture fix removed ten thousand questions.

## Every core

The machine has 6 cores, and `stats` used one. Simulating 20 000 races is 20 000 separate jobs: each race has its own
seed and touches nothing the others touch. Work like that splits cleanly. Each task gets a share of the seeds and its
own `Tally` to count into:

<<< @/code/steps/65-faster/src/stats.zig#count-range

and `countWins` starts one task per core, waits for all of them, and adds up their tallies:

<<< @/code/steps/65-faster/src/stats.zig#count-wins

It uses `Group.async`, not `concurrent` as in [Many clients at once](/guide/networking/57-many-clients). There, a
task that waited on a socket had to have a thread of its own, or it would block the others. These tasks never wait:
they compute and finish. `async` runs them on other threads when it can, and right here, in order, when it can't.
Either way the answer is the same, so `async` is the right promise to ask for.

The tasks share nothing while they run (each writes only its own tally), so there's nothing to lock. Sharing a single
tally would need a mutex, and the tasks would spend their time queuing for it.

### Measured

`taskset -c` runs a program on only the CPUs you name, so one build can be timed on 1, 2, 4, 6 and all 12 (each of
the 6 cores runs two threads):

| CPUs | 20 000 races | Speedup |
|---|---|---|
| 1 | 1.58 s | 1× |
| 2 | 0.81 s | 2.0× |
| 4 | 0.41 s | 3.9× |
| 6 | 0.29 s | 5.4× |
| 12 | 0.27 s | 5.9× |

Nearly twice as fast for each doubling, up to the six real cores. The second thread on each core adds little: two
threads on one core share its arithmetic units, and this work keeps them busy. A speedup is also capped by the work
that can't be split (starting the tasks, adding up the tallies, printing), which is called **Amdahl's law**: if a
tenth of the work runs on one core, no number of cores makes the whole more than 10 times faster. Here that part is
tiny.

### Not one result different

Splitting work must not change the answer, and here it can't: every race uses its own seed, whichever task runs
it, and adding up whole numbers gives the same total in any order. (Adding floating-point numbers in a different
order can give a slightly different total, so a parallel sum of `f64`s needs more care.) The test checks every
split anyway, from no races to 500, over 1 to 1000 tasks:

```zig
test "split over any number of tasks, the counts are the same as one task's" {
    for ([_]u32{ 0, 1, 7, 500 }) |races| {
        var one: Tally = undefined;
        countRange(0, races, &one);
        for ([_]usize{ 1, 3, 12, 64, 1000 }) |parts| {
            try std.testing.expectEqualDeep(one, try countWins(std.testing.io, races, parts));
        }
    }
}
```

::: tip Try it
`zig build -Doptimize=ReleaseFast`, then `time ./zig-out/bin/stats 20000`, and again with `taskset -c 0` in front
(Linux). Then run step 64's `stats` the same way: same machine, one core, and the algorithm changes only.
:::

## In the game

The game's files (`stats.zig` and `sim/race.zig` changed):

::: code-group
<<< @/code/steps/65-faster/src/stats.zig [stats.zig]
<<< @/code/steps/65-faster/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/65-faster/build.zig [build.zig]
<<< @/code/steps/65-faster/src/bench.zig [bench.zig]
<<< @/code/steps/65-faster/src/board/events.zig [board/events.zig]
<<< @/code/steps/65-faster/src/board/http.zig [board/http.zig]
<<< @/code/steps/65-faster/src/board/main.zig [board/main.zig]
<<< @/code/steps/65-faster/src/board/protocol.zig [board/protocol.zig]
<<< @/code/steps/65-faster/src/board/races.zig [board/races.zig]
<<< @/code/steps/65-faster/src/board/sio/engine.zig [board/sio/engine.zig]
<<< @/code/steps/65-faster/src/board/sio/hub.zig [board/sio/hub.zig]
<<< @/code/steps/65-faster/src/board/sio/packet.zig [board/sio/packet.zig]
<<< @/code/steps/65-faster/src/board/sio/socket.zig [board/sio/socket.zig]
<<< @/code/steps/65-faster/src/board/web.zig [board/web.zig]
<<< @/code/steps/65-faster/src/board/ws.zig [board/ws.zig]
<<< @/code/steps/65-faster/src/c/c.h [c/c.h]
<<< @/code/steps/65-faster/src/c/pace.c [c/pace.c]
<<< @/code/steps/65-faster/src/c/pace.h [c/pace.h]
<<< @/code/steps/65-faster/src/input.zig [input.zig]
<<< @/code/steps/65-faster/src/keys.zig [keys.zig]
<<< @/code/steps/65-faster/src/loop.zig [loop.zig]
<<< @/code/steps/65-faster/src/main.zig [main.zig]
<<< @/code/steps/65-faster/src/net/ip.zig [net/ip.zig]
<<< @/code/steps/65-faster/src/netinfo.zig [netinfo.zig]
<<< @/code/steps/65-faster/src/road.zig [road.zig]
<<< @/code/steps/65-faster/src/screen.zig [screen.zig]
<<< @/code/steps/65-faster/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/65-faster/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/65-faster/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/65-faster/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/65-faster/src/sim/db.zig [sim/db.zig]
<<< @/code/steps/65-faster/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/65-faster/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/65-faster/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/65-faster/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/65-faster/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/65-faster/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/65-faster/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/65-faster/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/65-faster/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/65-faster/src/terminal.zig [terminal.zig]
<<< @/code/steps/65-faster/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/65-faster.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/shipping/65-making-it-faster) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
