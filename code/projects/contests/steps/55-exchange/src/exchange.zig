//! The exchange argument: why a greedy choice is safe.
//!
//! A greedy algorithm takes the best-looking option and never reconsiders. Whether that is correct is not a
//! matter of taste, and it is not settled by passing tests - stage 6 measured an appealing greedy idea that is
//! wrong on 17.5% of inputs and only 3% off, which is exactly the kind of wrong that passes tests.
//!
//! The exchange argument is the proof technique that settles it. Take any optimal answer. Show that if it
//! disagrees with the greedy choice, you can swap two of its elements to agree with the greedy choice **without
//! making it worse**. Repeating the swap turns any optimal answer into the greedy one, so the greedy one is
//! optimal too.
//!
//! The useful part is that the argument tells you what to sort by. You do not guess an ordering and test it;
//! you write down the swap and read the ordering off it.

const std = @import("std");

pub const Job = struct {
    length: u64,
    weight: u64,
};

// #region schedule
/// Order jobs to minimise the total weighted completion time.
///
/// Each job finishes at the sum of the lengths up to and including it, and costs its weight times that. Sorting
/// by length is wrong; sorting by weight is wrong. The exchange argument gives the answer directly.
///
/// Take two adjacent jobs `a` then `b`, starting at time `t`. The cost of those two is
///
///     a.weight * (t + a.length) + b.weight * (t + a.length + b.length)
///
/// and swapping them gives
///
///     b.weight * (t + b.length) + a.weight * (t + b.length + a.length)
///
/// Everything else in the schedule is unchanged, because the two together occupy the same span either way.
/// Subtracting, `a` first is at least as good exactly when
///
///     a.length * b.weight <= b.length * a.weight
///
/// That comparison **is** the sort order, read straight off the swap. No guessing.
pub fn order(jobs: []Job) void {
    std.mem.sort(Job, jobs, {}, lessThan);
}

fn lessThan(_: void, a: Job, b: Job) bool {
    // Cross-multiplied so there is no division and no float: a.length / a.weight < b.length / b.weight.
    return a.length * b.weight < b.length * a.weight;
}

/// The total weighted completion time of a schedule, in the order given.
pub fn totalCost(jobs: []const Job) u128 {
    var time: u128 = 0;
    var total: u128 = 0;
    for (jobs) |j| {
        time += j.length;
        total += @as(u128, j.weight) * time;
    }
    return total;
}
// #endregion schedule

// #region intervals
/// The largest number of non-overlapping intervals, by taking the one that ends earliest.
///
/// The exchange argument: let an optimal answer's first interval be `x`, and let `g` be the one ending earliest.
/// Since `g` ends no later than `x`, replacing `x` with `g` cannot conflict with anything the optimal answer took
/// after `x`. So there is an optimal answer starting with `g`, and the argument repeats on what is left.
///
/// Note what this does **not** say. It does not say the earliest-ending interval is in every optimal answer; it
/// says there is an optimal answer containing it. That distinction is the whole content of the technique, and
/// confusing the two is how people end up believing wrong greedy algorithms.
pub fn mostIntervals(intervals: [][2]i64) usize {
    const Ctx = struct {
        fn byEnd(_: void, a: [2]i64, b: [2]i64) bool {
            if (a[1] != b[1]) return a[1] < b[1];
            return a[0] < b[0];
        }
    };
    std.mem.sort([2]i64, intervals, {}, Ctx.byEnd);

    var count: usize = 0;
    var last_end: i64 = std.math.minInt(i64);
    for (intervals) |iv| {
        if (iv[0] >= last_end) {
            count += 1;
            last_end = iv[1];
        }
    }
    return count;
}
// #endregion intervals

const testing = std.testing;

// #region worked
test "the schedule's order is decided by the swap, not by either field alone" {
    // Sorting by length alone would put the short job first; sorting by weight alone would put the heavy one
    // first. The ratio says otherwise.
    var jobs = [_]Job{
        .{ .length = 1, .weight = 1 }, // ratio 1
        .{ .length = 10, .weight = 100 }, // ratio 0.1 - goes first despite being ten times longer
    };
    order(&jobs);
    try testing.expectEqual(@as(u64, 10), jobs[0].length);

    // And it really is cheaper this way.
    var other = [_]Job{ .{ .length = 1, .weight = 1 }, .{ .length = 10, .weight = 100 } };
    try testing.expect(totalCost(&jobs) < totalCost(&other));
}
// #endregion worked

test "intervals: the earliest-ending choice" {
    var intervals = [_][2]i64{
        .{ 1, 10 }, // long, and overlaps everything
        .{ 1, 3 },
        .{ 3, 5 },
        .{ 5, 7 },
    };
    try testing.expectEqual(@as(usize, 3), mostIntervals(&intervals));
}

// #region cross
test "the greedy schedule matches the best of every permutation" {
    var rng = std.Random.DefaultPrng.init(1010);
    const r = rng.random();

    for (0..2000) |_| {
        const n = r.intRangeAtMost(usize, 1, 7);
        var jobs: [7]Job = undefined;
        for (jobs[0..n]) |*j| j.* = .{
            .length = r.intRangeAtMost(u64, 1, 20),
            .weight = r.intRangeAtMost(u64, 1, 20),
        };

        var greedy: [7]Job = undefined;
        @memcpy(greedy[0..n], jobs[0..n]);
        order(greedy[0..n]);
        const greedy_cost = totalCost(greedy[0..n]);

        // Every permutation, by Heap's algorithm.
        var best: u128 = std.math.maxInt(u128);
        var perm: [7]Job = undefined;
        @memcpy(perm[0..n], jobs[0..n]);
        var counters: [7]usize = @splat(0);
        best = @min(best, totalCost(perm[0..n]));
        var i: usize = 0;
        while (i < n) {
            if (counters[i] < i) {
                const swap_with = if (i % 2 == 0) 0 else counters[i];
                const tmp = perm[swap_with];
                perm[swap_with] = perm[i];
                perm[i] = tmp;
                best = @min(best, totalCost(perm[0..n]));
                counters[i] += 1;
                i = 0;
            } else {
                counters[i] = 0;
                i += 1;
            }
        }

        try testing.expectEqual(best, greedy_cost);
    }
}

test "the interval greedy matches an exhaustive search over subsets" {
    var rng = std.Random.DefaultPrng.init(2020);
    const r = rng.random();

    for (0..2000) |_| {
        const n = r.intRangeAtMost(usize, 1, 14);
        var intervals: [14][2]i64 = undefined;
        for (intervals[0..n]) |*iv| {
            const start = r.intRangeAtMost(i64, 0, 20);
            iv.* = .{ start, start + r.intRangeAtMost(i64, 1, 8) };
        }

        var copy: [14][2]i64 = undefined;
        @memcpy(copy[0..n], intervals[0..n]);
        const greedy = mostIntervals(copy[0..n]);

        // Every subset, checked for overlaps.
        var best: usize = 0;
        var mask: u32 = 0;
        while (mask < @as(u32, 1) << @intCast(n)) : (mask += 1) {
            var chosen: [14][2]i64 = undefined;
            var count: usize = 0;
            for (0..n) |k| {
                if (mask & (@as(u32, 1) << @intCast(k)) != 0) {
                    chosen[count] = intervals[k];
                    count += 1;
                }
            }
            var ok = true;
            for (0..count) |a| {
                for (a + 1..count) |b| {
                    if (chosen[a][0] < chosen[b][1] and chosen[b][0] < chosen[a][1]) ok = false;
                }
            }
            if (ok) best = @max(best, count);
        }

        try testing.expectEqual(best, greedy);
    }
}
// #endregion cross

// #region wrongsort
test "sorting by length or by weight alone is wrong, and the test says by how much" {
    var rng = std.Random.DefaultPrng.init(3030);
    const r = rng.random();

    var by_length_worse: usize = 0;
    var by_weight_worse: usize = 0;
    const rounds = 2000;

    for (0..rounds) |_| {
        var jobs: [6]Job = undefined;
        for (&jobs) |*j| j.* = .{
            .length = r.intRangeAtMost(u64, 1, 20),
            .weight = r.intRangeAtMost(u64, 1, 20),
        };

        var good = jobs;
        order(&good);
        const best = totalCost(&good);

        var by_length = jobs;
        std.mem.sort(Job, &by_length, {}, struct {
            fn f(_: void, a: Job, b: Job) bool {
                return a.length < b.length;
            }
        }.f);
        if (totalCost(&by_length) > best) by_length_worse += 1;

        var by_weight = jobs;
        std.mem.sort(Job, &by_weight, {}, struct {
            fn f(_: void, a: Job, b: Job) bool {
                return a.weight > b.weight;
            }
        }.f);
        if (totalCost(&by_weight) > best) by_weight_worse += 1;
    }

    // Both plausible orderings are wrong on most inputs. Asserting that they are *often* wrong, rather than
    // merely that they can be, is what makes this a useful test rather than a reassuring one.
    try testing.expect(by_length_worse > rounds / 2);
    try testing.expect(by_weight_worse > rounds / 2);
}
// #endregion wrongsort
