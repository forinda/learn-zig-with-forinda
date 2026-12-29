//! contests: arithmetic under a modulus.

const std = @import("std");
const m = @import("modular.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region overflow
    // Where the overflow actually lives: not in the answer, in the intermediate value.
    {
        const p: u64 = 18_446_744_073_709_551_557; // the largest prime below 2^64
        const a = p - 1;
        const b = p - 2;

        try out.print("working modulo {d}, the largest prime below 2^64\n", .{p});
        try out.print("  a + b overflows u64: {s}, yet add(a, b) = {d}\n", .{
            if (@addWithOverflow(a, b)[1] == 1) "yes" else "no",
            m.add(a, b, p),
        });
        try out.print("  a * b overflows u64: {s}, yet mul(a, b) = {d}\n", .{
            if (@mulWithOverflow(a, b)[1] == 1) "yes" else "no",
            m.mul(a, b, p),
        });
        try out.writeAll("  Both answers are small. a is -1 and b is -2 modulo p, so their product is 2.\n");
        try out.writeAll("  The overflow was never in the answer: it was in the value on the way there,\n");
        try out.writeAll("  which is why `(a * b) % m` is the wrong shape and widening to u128 is the fix.\n\n");
    }
    // #endregion overflow

    // #region power
    // Fast exponentiation, against multiplying in a loop.
    {
        try out.writeAll("raising to a power, modulo 1000000007\n");
        try out.writeAll("          exponent     multiplications        loop     squaring\n");
        for ([_]u64{ 1_000, 1_000_000, 1_000_000_000, 1_000_000_000_000_000_000 }) |e| {
            var loop_ms: f64 = -1;
            if (e <= 1_000_000_000) {
                const started = std.Io.Clock.now(.awake, init.io);
                var acc: u64 = 1;
                var i: u64 = 0;
                while (i < e) : (i += 1) acc = acc * 3 % m.big;
                loop_ms = nanos(started, init.io);
                std.mem.doNotOptimizeAway(acc);
            }

            const started = std.Io.Clock.now(.awake, init.io);
            const fast = m.power(3, e, m.big);
            const fast_ms = nanos(started, init.io);
            std.mem.doNotOptimizeAway(fast);

            var bits: u64 = 0;
            var x = e;
            while (x > 0) : (x >>= 1) bits += 1;

            if (loop_ms >= 0) {
                try out.print("  {d: >16}   {d: >17}   {d: >7.1} ms   {d: >6.5} ms\n", .{ e, bits, loop_ms, fast_ms });
            } else {
                try out.print("  {d: >16}   {d: >17}   {s: >10}   {d: >6.5} ms\n", .{ e, bits, "years", fast_ms });
            }
        }
        try out.writeAll("  The third column is how many multiplications squaring needs: about log2(e).\n");
        try out.writeAll("  At 10^18, measured from the 10^9 row, the loop would take about 95 years.\n\n");
    }
    // #endregion power

    // #region inverse
    // There is no division, and what replaces it.
    {
        try out.writeAll("dividing, which means multiplying by an inverse\n");
        try out.writeAll("        a / b   mod        inverse of b     answer   check\n");
        for ([_][3]u64{ .{ 6, 3, 7 }, .{ 1, 2, 7 }, .{ 10, 7, 13 }, .{ 1, 2, 4 }, .{ 1, 6, 9 } }) |spec| {
            const a = spec[0];
            const b = spec[1];
            const mod = spec[2];
            if (m.inverse(b, mod)) |inv| {
                const answer = m.divide(a, b, mod).?;
                try out.print("  {d: >5} / {d: <3}  {d: >4}        {d: >12}   {d: >8}   {d} * {d} = {d}\n", .{
                    a, b, mod, inv, answer, answer, b, m.mul(answer, b, mod),
                });
            } else {
                try out.print("  {d: >5} / {d: <3}  {d: >4}        {s: >12}   {s: >8}   gcd({d}, {d}) is not 1\n", .{
                    a, b, mod, "none", "none", b, mod,
                });
            }
        }
        try out.writeAll("  The last two have no answer at all, and that is not a failure to compute one:\n");
        try out.writeAll("  there is genuinely no x with 2x = 1 mod 4. An inverse exists exactly when b and\n");
        try out.writeAll("  the modulus share no factor, which is why contest moduli are prime.\n");
    }
    // #endregion inverse
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("gcd.zig");
    _ = @import("modular.zig");
}
