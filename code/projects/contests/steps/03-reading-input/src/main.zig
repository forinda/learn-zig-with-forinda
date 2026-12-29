//! contests: the algorithms a contest assumes. Step 3: reading a million numbers without wasting the time limit.

const std = @import("std");
const builtin = @import("builtin");
const scan = @import("scan.zig");

const count = 1_000_000;

/// The text to parse, and somewhere to put the answers. Both are static: a hot loop that allocates is measuring
/// the allocator as much as the parsing.
var text: [12 * count]u8 = undefined;
var values: [count]i64 = undefined;

/// Write `count` numbers into `text` and return the bytes used, so both parsers read exactly the same input.
fn buildInput() []const u8 {
    var rng = std.Random.DefaultPrng.init(2026);
    const r = rng.random();
    var w: usize = 0;
    for (0..count) |i| {
        const v = r.intRangeAtMost(i64, -1_000_000, 1_000_000);
        w += (std.fmt.bufPrint(text[w..], "{d}", .{v}) catch unreachable).len;
        text[w] = if (i % 10 == 9) '\n' else ' ';
        w += 1;
    }
    return text[0..w];
}

// #region hand
/// Read every number with the scanner. No allocator, no format string, one pass over the bytes.
fn readByHand(bytes: []const u8) usize {
    var s = scan.Scanner.init(bytes);
    var n: usize = 0;
    while (s.next()) |v| : (n += 1) values[n] = v;
    return n;
}
// #endregion hand

// #region stdlib
/// Read every number by splitting into words and parsing each one.
fn readWithParseInt(bytes: []const u8) usize {
    var words = std.mem.tokenizeAny(u8, bytes, " \n\r\t");
    var n: usize = 0;
    while (words.next()) |w| : (n += 1) values[n] = std.fmt.parseInt(i64, w, 10) catch 0;
    return n;
}
// #endregion stdlib

fn timeNs(io: std.Io, comptime f: anytype, bytes: []const u8, runs: usize) u64 {
    var best: u64 = std.math.maxInt(u64);
    for (0..runs) |_| {
        const started = std.Io.Clock.now(.awake, io);
        std.mem.doNotOptimizeAway(f(bytes));
        const ns: u64 = @intCast(@max(started.durationTo(std.Io.Clock.now(.awake, io)).nanoseconds, 1));
        best = @min(best, ns);
    }
    return best;
}

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const bytes = buildInput();
    try out.print("built in {s}\n{d} numbers, {d} bytes of input\n\n", .{ @tagName(builtin.mode), count, bytes.len });

    // Both must read the same numbers, or the comparison is between a parser and a bug.
    const by_hand = readByHand(bytes);
    const first_by_hand = values[0];
    const by_stdlib = readWithParseInt(bytes);
    try out.print("scanner read {d}, parseInt read {d}, first number {d} both ways: {s}\n\n", .{
        by_hand,
        by_stdlib,
        first_by_hand,
        if (by_hand == by_stdlib and first_by_hand == values[0]) "yes" else "NO",
    });

    const hand_ns = timeNs(init.io, readByHand, bytes, 5);
    const std_ns = timeNs(init.io, readWithParseInt, bytes, 5);
    try out.print("{s:<18}{d:>6.2} ms\n", .{ "scanner", @as(f64, @floatFromInt(hand_ns)) / 1e6 });
    try out.print("{s:<18}{d:>6.2} ms\n", .{ "tokenize+parseInt", @as(f64, @floatFromInt(std_ns)) / 1e6 });
    try out.print("\nratio {d:.2}x\n", .{@as(f64, @floatFromInt(std_ns)) / @as(f64, @floatFromInt(hand_ns))});
}

test "the input the program builds is read identically by both parsers" {
    const bytes = buildInput();
    const a = readByHand(bytes);
    const first = values[0];
    const b = readWithParseInt(bytes);
    try std.testing.expectEqual(count, a);
    try std.testing.expectEqual(a, b);
    try std.testing.expectEqual(first, values[0]);
}
