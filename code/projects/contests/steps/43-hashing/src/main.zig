//! contests: hashing a string, and the chance of being wrong.

const std = @import("std");
const hashing = @import("hashing.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [8192]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;

    // #region speed
    // Comparing substrings: hashing against the scan.
    {
        const n: usize = 200_000;
        const text = try gpa.alloc(u8, n);
        defer gpa.free(text);
        const prefix = try gpa.alloc(u64, n + 1);
        defer gpa.free(prefix);
        const power = try gpa.alloc(u64, n + 1);
        defer gpa.free(power);

        // All one letter, which is the worst case for the scan: every comparison runs to the end.
        @memset(text, 'a');

        const build_started = std.Io.Clock.now(.awake, init.io);
        const h = hashing.Hash.init(text, 131, prefix, power);
        const build_ms = nanos(build_started, init.io);

        const half = n / 2;
        var hash_equal: usize = 0;
        const hash_started = std.Io.Clock.now(.awake, init.io);
        for (0..half) |i| {
            if (h.of(i, i + half) == h.of(0, half)) hash_equal += 1;
        }
        const hash_ms = nanos(hash_started, init.io);

        var scan_equal: usize = 0;
        const scan_started = std.Io.Clock.now(.awake, init.io);
        for (0..half) |i| {
            if (std.mem.eql(u8, text[i .. i + half], text[0..half])) scan_equal += 1;
        }
        const scan_ms = nanos(scan_started, init.io);

        try out.print("comparing one {d}-character substring against {d} others\n", .{ half, half });
        try out.print("  scanning        {d: >9.2} ms\n", .{scan_ms});
        try out.print("  hashing         {d: >9.2} ms  (plus {d:.2} ms to prepare)\n", .{ hash_ms, build_ms });
        try out.print("  both say {d} are equal, and hashing is {d:.0}x faster\n", .{
            hash_equal,
            scan_ms / (hash_ms + build_ms),
        });
        try out.writeAll("  All one letter, which is the scan's worst case: every comparison runs to the end.\n");
        try out.writeAll("  On random text the scan stops at the first character and this gap disappears -\n");
        try out.writeAll("  so what hashing buys is a guarantee, not a speed-up on typical input.\n\n");
    }
    // #endregion speed

    // #region collisions
    // The chance of being wrong, predicted and then measured.
    {
        try out.writeAll("how often two different strings share a hash\n");
        try out.writeAll("     strings hashed     birthday prediction       measured\n");

        for ([_]usize{ 100_000, 1_000_000, 4_000_000 }) |count| {
            const seen = try gpa.alloc(u64, count);
            defer gpa.free(seen);

            // Distinct strings: the decimal digits of each number, hashed.
            var text: [24]u8 = undefined;
            var prefix: [32]u64 = undefined;
            var power: [32]u64 = undefined;
            for (0..count) |i| {
                const written = std.fmt.printInt(&text, i, 10, .lower, .{});
                const h = hashing.Hash.init(text[0..written], 131, &prefix, &power);
                seen[i] = h.of(0, written);
            }

            std.mem.sort(u64, seen, {}, std.sort.asc(u64));
            var collisions: usize = 0;
            for (1..count) |i| {
                if (seen[i] == seen[i - 1]) collisions += 1;
            }

            // The birthday bound: with k values drawn from m, expect about k^2 / (2m) collisions.
            const k: f64 = @floatFromInt(count);
            const m: f64 = @floatFromInt(hashing.mod);
            const expected = k * k / (2 * m);

            try out.print("  {d: >16}   {d: >21.8}   {d: >12}\n", .{ count, expected, collisions });
        }
        try out.writeAll("  The modulus is 2^61 - 1, so four million strings expect one collision about every\n");
        try out.writeAll("  288000 runs. Zero measured is what that predicts, not evidence of safety: a run\n");
        try out.writeAll("  that finds none is the overwhelmingly likely outcome either way.\n");
        try out.writeAll("  That is the number to quote when asked whether hashing is safe - not 'it works',\n");
        try out.writeAll("  but 'about k^2/2m, and here are k and m'.\n\n");
    }
    // #endregion collisions

    // #region wrapping
    // Why the modulus must be a prime rather than 2^64.
    {
        // Thue-Morse strings: t(0) = "a", t(k+1) = t(k) followed by its complement. Two of them of the same
        // length collide under ANY base when the modulus is a power of two.
        var a: std.ArrayList(u8) = .empty;
        defer a.deinit(gpa);
        var b: std.ArrayList(u8) = .empty;
        defer b.deinit(gpa);
        try a.append(gpa, 'a');
        try b.append(gpa, 'b');
        for (0..12) |_| {
            const alen = a.items.len;
            const blen = b.items.len;
            for (0..blen) |i| try a.append(gpa, b.items[i]);
            for (0..alen) |i| try b.append(gpa, a.items[i]);
        }

        try out.print("two Thue-Morse strings of {d} characters each\n", .{a.items.len});
        try out.print("  they differ: {s}\n", .{if (!std.mem.eql(u8, a.items, b.items)) "yes" else "no"});

        // Hash both with wrapping u64 arithmetic, for several bases.
        try out.writeAll("     base   modulus 2^64 (wrapping)      modulus 2^61 - 1\n");
        for ([_]u64{ 31, 131, 1_000_003 }) |base| {
            var wrap_a: u64 = 0;
            var wrap_b: u64 = 0;
            for (a.items) |c| wrap_a = wrap_a *% base +% c;
            for (b.items) |c| wrap_b = wrap_b *% base +% c;

            const prefix = try gpa.alloc(u64, a.items.len + 1);
            defer gpa.free(prefix);
            const power = try gpa.alloc(u64, a.items.len + 1);
            defer gpa.free(power);
            const ha = hashing.Hash.init(a.items, base, prefix, power).of(0, a.items.len);
            const hb = hashing.Hash.init(b.items, base, prefix, power).of(0, b.items.len);

            try out.print("  {d: >7}   {s: >22}   {s: >19}\n", .{
                base,
                if (wrap_a == wrap_b) "COLLIDE" else "differ",
                if (ha == hb) "COLLIDE" else "differ",
            });
        }
        try out.writeAll("  Letting the arithmetic wrap is the common shortcut, and it is breakable: these\n");
        try out.writeAll("  strings collide under every base, so a contest with anti-hash tests finds them.\n");
        try out.writeAll("  A prime modulus has no such family, which is the whole reason for the u128.\n");
    }
    // #endregion wrapping
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("hashing.zig");
}
