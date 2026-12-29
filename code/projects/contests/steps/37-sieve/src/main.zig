//! contests: primes and factorising.

const std = @import("std");
const sieve = @import("sieve.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;

    // #region speed
    // The sieve at a contest-sized limit.
    {
        const n: usize = 50_000_000;
        const is_prime = try gpa.alloc(bool, n + 1);
        defer gpa.free(is_prime);

        const started = std.Io.Clock.now(.awake, init.io);
        sieve.sieve(n, is_prime);
        const took = nanos(started, init.io);

        var count: usize = 0;
        for (is_prime[0 .. n + 1]) |p| {
            if (p) count += 1;
        }

        try out.print("every prime up to {d}\n", .{n});
        try out.print("  found {d} of them in {d:.0} ms\n", .{ count, took });
        try out.print("  that is one in {d:.1}, and n/ln(n) predicts {d:.0}\n", .{
            @as(f64, @floatFromInt(n)) / @as(f64, @floatFromInt(count)),
            @as(f64, @floatFromInt(n)) / @log(@as(f64, @floatFromInt(n))),
        });
        try out.writeAll("  The density thins slowly: the prediction is the prime number theorem,\n");
        try out.writeAll("  and the agreement is why you can guess how many primes a range holds.\n\n");
    }
    // #endregion speed

    // #region many
    // Factorising many numbers: trial division each time, against one sieve and a walk.
    {
        const n: u32 = 200_000;
        const smallest = try gpa.alloc(u32, n + 1);
        defer gpa.free(smallest);

        const build_started = std.Io.Clock.now(.awake, init.io);
        sieve.smallestFactors(n, smallest);
        const build_ms = nanos(build_started, init.io);

        var table_pairs: usize = 0;
        const walk_started = std.Io.Clock.now(.awake, init.io);
        {
            var out_pairs: [32][2]u32 = undefined;
            var x: u32 = 2;
            while (x <= n) : (x += 1) table_pairs += sieve.factorise(x, smallest, &out_pairs);
        }
        const walk_ms = nanos(walk_started, init.io);

        var trial_pairs: usize = 0;
        const trial_started = std.Io.Clock.now(.awake, init.io);
        {
            var out_pairs: [32][2]u64 = undefined;
            var x: u64 = 2;
            while (x <= n) : (x += 1) trial_pairs += sieve.trialDivide(x, &out_pairs);
        }
        const trial_ms = nanos(trial_started, init.io);

        try out.print("factorising every number from 2 to {d}\n", .{n});
        try out.print("  trial division each time   {d: >8.2} ms\n", .{trial_ms});
        try out.print("  one sieve, then a walk     {d: >8.2} ms  ({d:.2} to build, {d:.2} to walk)\n", .{
            build_ms + walk_ms, build_ms, walk_ms,
        });
        try out.print("  same {d} prime powers: {s}, and the table is {d:.0}x faster\n", .{
            table_pairs,
            if (table_pairs == trial_pairs) "yes" else "NO",
            trial_ms / (build_ms + walk_ms),
        });
        try out.writeAll("  The walk does no searching at all: divide by the recorded factor and repeat,\n");
        try out.writeAll("  which is at most log2(n) steps because each division at least halves the number.\n\n");
    }
    // #endregion many

    // #region one
    // Factorising one large number, where no sieve is possible.
    {
        try out.writeAll("factorising one number, with no table\n");
        try out.writeAll("                    number                     factors        time\n");
        for ([_]u64{ 1_000_000_007, 1_000_000_000_000_000_000, 897_612_484_786_617_600, 999_999_999_989, 1_000_000_000_000_000_003 }) |x| {
            var out_pairs: [64][2]u64 = undefined;
            const started = std.Io.Clock.now(.awake, init.io);
            const count = sieve.trialDivide(x, &out_pairs);
            const took = nanos(started, init.io);
            try out.print("  {d: >24}   ", .{x});
            for (out_pairs[0..count]) |pair| {
                if (pair[1] == 1) try out.print("{d} ", .{pair[0]}) else try out.print("{d}^{d} ", .{ pair[0], pair[1] });
            }
            try out.print("  {d:.0} ms\n", .{took});
        }
        try out.writeAll("  Look at the spread rather than the slowest line. A number with small factors is\n");
        try out.writeAll("  stripped at once and finishes instantly; a prime makes the loop run the whole way\n");
        try out.writeAll("  to sqrt(n). So the cost follows the number's shape, not its size, and the worst\n");
        try out.writeAll("  case - a prime near 10^18 - is about 10^9 steps. A sieve that far would need an\n");
        try out.writeAll("  exabyte, so for one number there is no table to reach for.\n");
    }
    // #endregion one
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("sieve.zig");
}
