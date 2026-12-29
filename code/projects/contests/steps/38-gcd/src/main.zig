//! contests: the greatest common divisor, extended.

const std = @import("std");
const g = @import("gcd.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region steps
    // How few steps the algorithm takes, even at the limit of a u64.
    {
        try out.writeAll("how many steps gcd(a, b) takes\n");
        try out.writeAll("                       a                       b   steps\n");
        // Consecutive Fibonacci numbers are the worst case, which is a fact worth checking rather than quoting.
        var prev: u64 = 1;
        var curr: u64 = 1;
        while (curr < 7_000_000_000_000_000_000) {
            const next = prev + curr;
            prev = curr;
            curr = next;
        }
        try out.print("  {d: >22}  {d: >22}   {d: >5}   (consecutive Fibonacci: the worst case)\n", .{ curr, prev, countSteps(curr, prev) });
        try out.print("  {d: >22}  {d: >22}   {d: >5}\n", .{ @as(u64, 18_446_744_073_709_551_615), @as(u64, 12_200_160_415_121_876_738), countSteps(18_446_744_073_709_551_615, 12_200_160_415_121_876_738) });
        try out.print("  {d: >22}  {d: >22}   {d: >5}\n", .{ @as(u64, 1_000_000_000_000_000_000), @as(u64, 999_999_999_999_999_999), countSteps(1_000_000_000_000_000_000, 999_999_999_999_999_999) });
        try out.print("  {d: >22}  {d: >22}   {d: >5}\n", .{ @as(u64, 1_000_000_000_000_000_000), @as(u64, 500_000_000_000_000_000), countSteps(1_000_000_000_000_000_000, 500_000_000_000_000_000) });
        try out.writeAll("  Two steps at least halve the larger number, so the bound is about 2*log2(n):\n");
        try out.writeAll("  roughly 90 at the top of a u64, and the Fibonacci pair is what reaches it.\n\n");
    }
    // #endregion steps

    // #region overflow
    // The lcm, and the order of operations that decides whether it works.
    {
        const a: u64 = 4_294_967_298; // 2^32 + 2
        const b: u64 = 4_294_967_300; // 2^32 + 4
        const common = g.gcd(a, b);
        const product = @mulWithOverflow(a, b);

        try out.print("lcm({d}, {d})\n", .{ a, b });
        try out.print("  their gcd is {d}\n", .{common});
        try out.print("  a * b overflows u64: {s}\n", .{if (product[1] == 1) "yes" else "no"});
        try out.print("  a / gcd * b         = {d}\n", .{g.lcm(a, b)});
        try out.writeAll("  Dividing first is exact, because the gcd divides a. Multiplying first is not an\n");
        try out.writeAll("  option that is merely risky - here it is simply wrong, and wrong silently.\n");
        try out.writeAll("  Just under 2^32 each would NOT have overflowed: (2^32-4)*(2^32-6) still fits.\n");
        try out.writeAll("  Worth checking before claiming a case overflows, which this page had to.\n\n");
    }
    // #endregion overflow

    // #region identity
    // The extended version, which is the reason this step exists.
    {
        try out.writeAll("a*x + b*y = gcd(a, b)\n");
        try out.writeAll("      a      b   gcd        x        y   check\n");
        for ([_][2]i64{ .{ 3, 5 }, .{ 48, 18 }, .{ 17, 5 }, .{ 240, 46 }, .{ 7, 7 } }) |pair| {
            const e = g.extended(pair[0], pair[1]);
            try out.print("  {d: >5}  {d: >5}  {d: >4}  {d: >7}  {d: >7}   {d}\n", .{
                @as(u64, @intCast(pair[0])),  @as(u64, @intCast(pair[1])),  @as(u64, @intCast(e.g)),
                e.x, e.y, pair[0] * e.x + pair[1] * e.y,
            });
        }
        try out.writeAll("  Note the negatives. They are not an edge case: for 3 and 5 the only small answer\n");
        try out.writeAll("  is 3*2 + 5*(-1) = 1, so unsigned types make this quietly wrong rather than loud.\n");
        try out.writeAll("  The next step turns this identity into modular inverses, which is what it is for.\n");
    }
    // #endregion identity
}

/// How many times the loop goes round.
fn countSteps(a: u64, b: u64) u32 {
    var x = a;
    var y = b;
    var steps: u32 = 0;
    while (y != 0) : (steps += 1) {
        const t = x % y;
        x = y;
        y = t;
    }
    return steps;
}

test {
    _ = @import("gcd.zig");
}
