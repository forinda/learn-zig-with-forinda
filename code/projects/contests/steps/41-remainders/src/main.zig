//! contests: the Chinese remainder theorem.

const std = @import("std");
const rem = @import("remainders.zig");
const m = @import("modular.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region worked
    {
        const got = rem.combineAll(&[_]i64{ 2, 3, 2 }, &[_]i64{ 3, 5, 7 }).?;
        try out.writeAll("x = 2 mod 3, x = 3 mod 5, x = 2 mod 7\n");
        try out.print("  x = {d}, and every x = {d} + {d}k works\n", .{ got.r, got.r, got.m });
        try out.print("  check: {d} mod 3 = {d}, mod 5 = {d}, mod 7 = {d}\n", .{
            got.r, @mod(got.r, 3), @mod(got.r, 5), @mod(got.r, 7),
        });
        try out.writeAll("  The moduli multiply to 105, and the answer is unique within any run of 105.\n\n");
    }
    // #endregion worked

    // #region contradiction
    {
        try out.writeAll("when two congruences cannot both hold\n");
        for ([_][4]i64{ .{ 1, 2, 3, 4 }, .{ 1, 2, 2, 4 }, .{ 3, 6, 5, 10 }, .{ 2, 6, 8, 10 } }) |spec| {
            if (rem.combine(spec[0], spec[1], spec[2], spec[3])) |got| {
                try out.print("  x = {d} mod {d} and x = {d} mod {d}   ->  x = {d} mod {d}\n", .{
                    spec[0], spec[1], spec[2], spec[3], got.r, got.m,
                });
            } else {
                try out.print("  x = {d} mod {d} and x = {d} mod {d}   ->  impossible\n", .{
                    spec[0], spec[1], spec[2], spec[3],
                });
            }
        }
        try out.writeAll("  The rule is that gcd of the moduli must divide the difference of the remainders.\n");
        try out.writeAll("  With coprime moduli that is automatic, which is why the usual statement assumes it -\n");
        try out.writeAll("  but 'impossible' is a real answer and worth returning rather than assuming away.\n\n");
    }
    // #endregion contradiction

    // #region rebuild
    // The practical use: carrying a value as several small remainders.
    {
        const moduli = [_]i64{ 1_000_000_007, 998_244_353 };
        const carried: i64 = 123_456_789_012_345;
        var remainders: [2]i64 = undefined;
        for (moduli, 0..) |mi, i| remainders[i] = @mod(carried, mi);

        const got = rem.combineAll(&remainders, &moduli).?;
        try out.writeAll("carrying one value as two remainders\n");
        try out.print("  the value            {d}\n", .{carried});
        try out.print("  mod {d}       {d}\n", .{ moduli[0], remainders[0] });
        try out.print("  mod {d}        {d}\n", .{ moduli[1], remainders[1] });
        try out.print("  rebuilt              {d}   correct: {s}\n", .{
            got.r,
            if (got.r == carried) "yes" else "NO",
        });
        try out.print("  unique up to         {d}\n", .{got.m});
        try out.writeAll("  Two 30-bit moduli together address about 10^18, which is the point: a calculation\n");
        try out.writeAll("  that overflows one of them can be done under both and reassembled afterwards.\n");
        try out.writeAll("  Same idea as working in base 10 one digit at a time, with remainders for digits.\n");
    }
    // #endregion rebuild
}

test {
    _ = @import("gcd.zig");
    _ = @import("modular.zig");
    _ = @import("remainders.zig");
}
