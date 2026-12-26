//! Colours for every terminal: millions, 256, sixteen, or none at all.

const std = @import("std");
const Color = @import("color.zig").Color;
const few = @import("few.zig");

// #region depth
/// How many colours a terminal has.
pub const Depth = enum {
    none,
    sixteen,
    many,
    full,

    /// `terminal` is false if the output goes to a file or to another program.
    pub fn find(terminal: bool, env: *const std.process.Environ.Map) Depth {
        // Whoever sets this doesn't want colours, whatever it's set to. See no-color.org.
        if (env.get("NO_COLOR")) |set| if (set.len > 0) return .none;
        if (!terminal) return .none;
        const term = env.get("TERM") orelse "";
        if (std.mem.eql(u8, term, "dumb")) return .none;
        if (env.get("COLORTERM")) |set| {
            if (std.mem.eql(u8, set, "truecolor") or std.mem.eql(u8, set, "24bit")) return .full;
        }
        if (std.mem.find(u8, term, "256color") != null) return .many;
        return .sixteen;
    }
};
// #endregion depth

// #region table
/// The first sixteen have names. What they really look like is up to the terminal, and these are the usual ones.
const sixteen: [16]Color = .{
    .{ .r = 0, .g = 0, .b = 0 },       .{ .r = 205, .g = 0, .b = 0 },
    .{ .r = 0, .g = 205, .b = 0 },     .{ .r = 205, .g = 205, .b = 0 },
    .{ .r = 0, .g = 0, .b = 238 },     .{ .r = 205, .g = 0, .b = 205 },
    .{ .r = 0, .g = 205, .b = 205 },   .{ .r = 229, .g = 229, .b = 229 },
    .{ .r = 127, .g = 127, .b = 127 }, .{ .r = 255, .g = 0, .b = 0 },
    .{ .r = 0, .g = 255, .b = 0 },     .{ .r = 255, .g = 255, .b = 0 },
    .{ .r = 92, .g = 92, .b = 255 },   .{ .r = 255, .g = 0, .b = 255 },
    .{ .r = 0, .g = 255, .b = 255 },   .{ .r = 255, .g = 255, .b = 255 },
};

/// All 256: the sixteen, then a cube of 6 × 6 × 6, and then 24 greys.
pub const all: [256]Color = table: {
    const steps = [6]u8{ 0, 95, 135, 175, 215, 255 };
    var some: [256]Color = undefined;
    some[0..16].* = sixteen;
    for (0..216) |i| some[16 + i] = .{ .r = steps[i / 36], .g = steps[i / 6 % 6], .b = steps[i % 6] };
    for (0..24) |i| some[232 + i] = .{ .r = 8 + 10 * i, .g = 8 + 10 * i, .b = 8 + 10 * i };
    break :table some;
};

/// The number of the nearest colour. The first sixteen aren't asked for 256, because nobody knows what they look like.
pub fn nearest(color: Color, depth: enum { sixteen, many }) u8 {
    return @intCast(switch (depth) {
        .sixteen => few.nearest(all[0..16], color),
        .many => 16 + few.nearest(all[16..], color),
    });
}
// #endregion table

// #region change
pub const Part = enum { text, behind };

/// Switches to a colour, or to what comes closest to it in this terminal.
pub fn change(out: *std.Io.Writer, depth: Depth, part: Part, color: Color) !void {
    const first: u8 = if (part == .text) 30 else 40;
    switch (depth) {
        .none => {},
        .sixteen => {
            const i = nearest(color, .sixteen);
            // 30 to 37, and the bright ones are 90 to 97. For what's behind, it's 10 more.
            try out.print("\x1b[{d}m", .{if (i < 8) first + i else first + 60 + i - 8});
        },
        .many => try out.print("\x1b[{d};5;{d}m", .{ first + 8, nearest(color, .many) }),
        .full => try out.print("\x1b[{d};2;{d};{d};{d}m", .{ first + 8, color.r, color.g, color.b }),
    }
}

/// Back to the colours from before.
pub fn reset(out: *std.Io.Writer, depth: Depth) !void {
    if (depth != .none) try out.writeAll("\x1b[0m");
}
// #endregion change

// #region test
fn testDepth(terminal: bool, set: []const [2][]const u8) !Depth {
    var env: std.process.Environ.Map = .init(std.testing.allocator);
    defer env.deinit();
    for (set) |pair| try env.put(pair[0], pair[1]);
    return .find(terminal, &env);
}

test "which colours there are" {
    const xterm = [2][]const u8{ "TERM", "xterm-256color" };
    const full = [2][]const u8{ "COLORTERM", "truecolor" };
    try std.testing.expectEqual(.full, try testDepth(true, &.{ xterm, full }));
    try std.testing.expectEqual(.many, try testDepth(true, &.{xterm}));
    try std.testing.expectEqual(.sixteen, try testDepth(true, &.{.{ "TERM", "xterm" }}));
    try std.testing.expectEqual(.none, try testDepth(true, &.{.{ "TERM", "dumb" }}));
    // Into a file, or if you don't want any. An empty NO_COLOR doesn't count.
    try std.testing.expectEqual(.none, try testDepth(false, &.{ xterm, full }));
    try std.testing.expectEqual(.none, try testDepth(true, &.{ xterm, full, .{ "NO_COLOR", "1" } }));
    try std.testing.expectEqual(.full, try testDepth(true, &.{ xterm, full, .{ "NO_COLOR", "" } }));
}

test "the nearest one" {
    const orange: Color = .{ .r = 255, .g = 135, .b = 0 };
    try std.testing.expectEqual(208, nearest(orange, .many));
    // A dark grey comes from the greys, since the cube has nothing between 0 and 95.
    try std.testing.expectEqual(236, nearest(.{ .r = 50, .g = 47, .b = 49 }, .many));
    try std.testing.expectEqual(9, nearest(.{ .r = 250, .g = 20, .b = 10 }, .sixteen));
    // Each of the 240 finds itself, or one that looks the same.
    for (all[16..]) |color| try std.testing.expectEqual(color, all[nearest(color, .many)]);
}

test "what's sent" {
    const orange: Color = .{ .r = 255, .g = 135, .b = 0 };
    for ([_]Depth{ .none, .sixteen, .many, .full }, [_][]const u8{
        "a", "\x1b[33ma\x1b[0m", "\x1b[38;5;208ma\x1b[0m", "\x1b[38;2;255;135;0ma\x1b[0m",
    }) |depth, expected| {
        var buffer: [64]u8 = undefined;
        var out: std.Io.Writer = .fixed(&buffer);
        try change(&out, depth, .text, orange);
        try out.writeByte('a');
        try reset(&out, depth);
        try std.testing.expectEqualStrings(expected, out.buffered());
    }
}
// #endregion test
