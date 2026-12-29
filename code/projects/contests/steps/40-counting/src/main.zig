//! contests: counting arrangements under a modulus.

const std = @import("std");
const counting = @import("counting.zig");
const m = @import("modular.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;
    const p = m.big;

    // #region why
    // Why the modulus is in the problem at all.
    {
        try out.writeAll("how big the answers get\n");
        try out.writeAll("          C(n, n/2)   digits in the true answer\n");
        for ([_]usize{ 10, 50, 100, 1000, 200_000 }) |n| {
            // log10 of C(n, n/2), by summing logs - the true value cannot be held.
            var logs: f64 = 0;
            for (1..n + 1) |i| logs += @log10(@as(f64, @floatFromInt(i)));
            for (1..n / 2 + 1) |i| logs -= @log10(@as(f64, @floatFromInt(i)));
            for (1..n - n / 2 + 1) |i| logs -= @log10(@as(f64, @floatFromInt(i)));
            try out.print("  {d: >17}   {d: >24.0}\n", .{ n, @floor(logs) + 1 });
        }
        try out.writeAll("  At n = 200000 the answer has about 60000 digits. A problem asking for it modulo\n");
        try out.writeAll("  a prime is not making the question harder - it is making it answerable at all.\n\n");
    }
    // #endregion why

    // #region backwards
    // Building the inverse factorials backwards, against one exponentiation per entry.
    {
        const n: usize = 1_000_000;
        const fact = try gpa.alloc(u64, n + 1);
        defer gpa.free(fact);
        const inv_fact = try gpa.alloc(u64, n + 1);
        defer gpa.free(inv_fact);

        const good_started = std.Io.Clock.now(.awake, init.io);
        counting.buildFactorials(n, p, fact, inv_fact);
        const good_ms = nanos(good_started, init.io);

        // The obvious way: one modular exponentiation per entry.
        const slow_inv = try gpa.alloc(u64, n + 1);
        defer gpa.free(slow_inv);
        const slow_started = std.Io.Clock.now(.awake, init.io);
        for (0..n + 1) |i| slow_inv[i] = m.inversePrime(fact[i], p);
        const slow_ms = nanos(slow_started, init.io);

        var agree = true;
        for (0..n + 1) |i| {
            if (slow_inv[i] != inv_fact[i]) agree = false;
        }

        try out.print("factorials and their inverses up to {d}, modulo {d}\n", .{ n, p });
        try out.print("  one exponentiation per entry   {d: >8.1} ms\n", .{slow_ms});
        try out.print("  backwards from a single one    {d: >8.1} ms\n", .{good_ms});
        try out.print("  same table: {s}, and backwards is {d:.0}x faster\n", .{
            if (agree) "yes" else "NO",
            slow_ms / good_ms,
        });
        try out.writeAll("  Because 1/(i-1)! = 1/i! * i, so one power and n multiplications do what\n");
        try out.writeAll("  n powers were doing. Six or seven times, not the hundredfold the framing suggests:\n");
        try out.writeAll("  each power is only about 30 multiplications, so the saving is 30x on the\n");
        try out.writeAll("  inverse half of a job whose other half was already multiplications.\n\n");
    }
    // #endregion backwards

    // #region vast
    // A single coefficient where no table could exist.
    {
        try out.writeAll("one coefficient, with no table\n");
        try out.writeAll("                            n     k            C(n, k) mod p\n");
        for ([_][2]u64{
            .{ 1_000_000_000_000_000_000, 1 },
            .{ 1_000_000_000_000_000_000, 2 },
            .{ 1_000_000_000_000_000_000, 10 },
            .{ 1_000_000_000_000_000_000, 1000 },
        }) |spec| {
            const started = std.Io.Clock.now(.awake, init.io);
            const answer = counting.chooseSmallK(spec[0], spec[1], p);
            const took = nanos(started, init.io);
            try out.print("  {d: >27}  {d: >4}   {d: >16}   {d:.4} ms\n", .{ spec[0], spec[1], answer, took });
        }
        try out.writeAll("  A factorial table to 10^18 cannot exist. This needs k multiplications and one\n");
        try out.writeAll("  inverse, so it follows k alone - and C(n, k) = C(n, n-k) keeps k small.\n");
        try out.print("  The last row is 0, and that is the right answer, not a bug: n mod p is {d}, so\n", .{@as(u64, 1_000_000_000_000_000_000) % p});
        try out.print("  the numerator term at i = {d} is a multiple of p and the whole product vanishes.\n", .{@as(u64, 1_000_000_000_000_000_000) % p});
        try out.writeAll("  Since p cannot divide k! for k < p, p really does divide C(n, k) itself.\n\n");
    }
    // #endregion vast

    // #region composite
    // When the modulus is not prime, the factorial method is not merely slower.
    {
        var row: [21]u64 = undefined;
        counting.pascalRow(20, 12, &row);
        try out.writeAll("C(20, k) modulo 12, which is not prime\n  ");
        for (row[0..11]) |x| try out.print("{d: >5}", .{x});
        try out.writeAll("\n  The factorial method needs the inverse of k! modulo 12, and");
        try out.print(" inverse(2, 12) is {s}.\n", .{if (m.inverse(2, 12) == null) "none" else "some"});
        try out.writeAll("  So it cannot be used at all, and Pascal's addition-only recurrence is the answer:\n");
        try out.writeAll("  O(n^2) instead of O(n), and no primality required.\n");
    }
    // #endregion composite
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("gcd.zig");
    _ = @import("modular.zig");
    _ = @import("counting.zig");
}
