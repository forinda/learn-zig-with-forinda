//! Charts made of characters: thin lines in braille dots, bars in eighths, and an axis with round numbers.

const std = @import("std");
const Color = @import("color.zig").Color;
const dots_ = @import("dots.zig");
const Dots = dots_.Dots;
const palette = @import("palette.zig");
const Depth = palette.Depth;
const Pixel = @import("picture.zig").Pixel;

// #region ring
/// The last so many numbers. A new one takes the place of the oldest.
pub fn Ring(comptime size: usize) type {
    return struct {
        numbers: [size]f32 = undefined,
        /// How many have come in all.
        count: usize = 0,

        const Self = @This();

        pub fn push(ring: *Self, number: f32) void {
            ring.numbers[ring.count % size] = number;
            ring.count += 1;
        }

        /// From the oldest to the newest, into `buffer`.
        pub fn all(ring: Self, buffer: *[size]f32) []f32 {
            const len = @min(ring.count, size);
            for (buffer[0..len], ring.count - len..) |*number, i| number.* = ring.numbers[i % size];
            return buffer[0..len];
        }
    };
}
// #endregion ring

// #region axis
/// From where to where a chart goes, and where its lines are.
pub const Axis = struct {
    low: f32,
    high: f32,
    step: f32,
    /// The same way up means ten times as much, and not the same amount more. `low` and `high` are then logarithms.
    tens: bool = false,

    /// For the logarithms of numbers, as in `@log10(number)`.
    pub fn ofTens(logarithms: []const f32) Axis {
        if (logarithms.len == 0) return .{ .low = -1, .high = 0, .step = 1, .tens = true };
        const low = std.mem.min(f32, logarithms);
        const high = std.mem.max(f32, logarithms);
        const more = @max(0.05, (1 - (high - low)) / 2);
        return .{ .low = low - more, .high = high + more, .step = 1, .tens = true };
    }

    /// Round numbers around all of these, with about so many steps.
    pub fn of(numbers: []const f32, steps: f32) Axis {
        if (numbers.len == 0) return .{ .low = 0, .high = 1, .step = 1 };
        var low = std.mem.min(f32, numbers);
        var high = std.mem.max(f32, numbers);
        // All the same: a line across the middle.
        if (high - low < 1e-6 * @max(@abs(high), 1)) {
            low -= 1;
            high += 1;
        }
        const step = round((high - low) / steps);
        return .{ .low = step * @floor(low / step), .high = step * @ceil(high / step), .step = step };
    }

    /// The next larger one of 1, 2, 5, 10, 20, 50 and so on, or of 0.5, 0.2, 0.1.
    fn round(rough: f32) f32 {
        const ten = std.math.pow(f32, 10, @floor(@log10(rough)));
        for ([_]f32{ 1, 2, 5 }) |some| if (some * ten >= rough * 0.999) return some * ten;
        return 10 * ten;
    }

    /// Where on the axis: 0 at the bottom and 1 at the top.
    pub fn part(axis: Axis, number: f32) f32 {
        return (number - axis.low) / (axis.high - axis.low);
    }

    /// What's on the left of line `y` of so many: a round number, if there's one here, and then the axis.
    pub fn label(axis: Axis, buffer: *[32]u8, y: usize, lines: usize) []const u8 {
        const high: f32 = @floatFromInt(4 * lines - 1);
        if (axis.tens) return axis.labelOfTens(buffer, y, high);
        var tick = axis.step * @ceil(axis.low / axis.step - 0.001);
        while (tick <= axis.high + axis.step / 1000) : (tick += axis.step) {
            const row: usize = @intFromFloat(@round(high - high * std.math.clamp(axis.part(tick), 0, 1)));
            if (row / 4 != y) continue;
            // Adding up steps doesn't always give exactly 0, and "-0.00" looks odd.
            const clean = if (@abs(tick) < axis.step / 2) 0 else tick;
            return std.fmt.bufPrint(buffer, "{d:>7.[1]} ┤", .{ clean, axis.digits() }) catch break;
        }
        return "        │";
    }

    /// 0.01, 0.1, 1 and so on, and if there's room for them, 0.02 and 0.05 too.
    fn labelOfTens(axis: Axis, buffer: *[32]u8, y: usize, high: f32) []const u8 {
        for ([_]f32{ 1, 2, 5 }) |some| {
            if (some > 1 and axis.high - axis.low > 2.5) break;
            var ten = @floor(axis.low);
            while (ten <= axis.high) : (ten += 1) {
                const part_ = axis.part(ten + @log10(some));
                if (part_ < 0 or part_ > 1) continue;
                const row: usize = @intFromFloat(@round(high - high * part_));
                if (row / 4 != y) continue;
                const digits_: usize = @intFromFloat(@max(-ten, 0));
                return std.fmt.bufPrint(buffer, "{d:>7.[1]} ┤", .{ some * std.math.pow(f32, 10, ten), digits_ }) catch break;
            }
        }
        return "        │";
    }

    /// How many digits behind the point the numbers need.
    fn digits(axis: Axis) usize {
        return @intFromFloat(@max(-@floor(@log10(axis.step * 1.001)), 0));
    }
};
// #endregion axis

// #region line
pub const Size = struct { columns: usize, lines: usize };

/// A line through all numbers, with the newest at the right edge. `room` is how many fit across.
pub fn trace(dots: Dots, axis: Axis, numbers: []const f32, room: usize) void {
    const wide: f32 = @floatFromInt(2 * dots.columns - 1);
    const high: f32 = @floatFromInt(4 * dots.lines - 1);
    var before: ?Pixel = null;
    for (numbers, 0..) |number, i| {
        const back: f32 = @floatFromInt(numbers.len - 1 - i);
        const here: Pixel = .{
            .x = @intFromFloat(@round(wide - back * wide / @as(f32, @floatFromInt(@max(room, 2) - 1)))),
            .y = @intFromFloat(@round(high - high * std.math.clamp(axis.part(number), 0, 1))),
        };
        dots.line(before orelse here, here);
        before = here;
    }
}

/// The same with its axis, as text.
pub fn line(
    gpa: std.mem.Allocator,
    out: *std.Io.Writer,
    depth: Depth,
    size: Size,
    axis: Axis,
    numbers: []const f32,
    room: usize,
) !void {
    const dots: Dots = try .init(gpa, size.columns, size.lines);
    defer dots.deinit(gpa);
    trace(dots, axis, numbers, room);
    for (0..size.lines) |y| {
        var buffer: [32]u8 = undefined;
        try out.writeAll(axis.label(&buffer, y, size.lines));
        try palette.change(out, depth, .text, .{ .r = 0, .g = 205, .b = 205 });
        for (dots.cells[y * size.columns ..][0..size.columns]) |cell| try out.writeAll(&dots_.character(cell));
        try palette.reset(out, depth);
        try out.writeByte('\n');
    }
}
// #endregion line

// #region bars
const blocks = [_][]const u8{ " ", "▁", "▂", "▃", "▄", "▅", "▆", "▇", "█" };

/// Bars side by side, each so many characters wide. `most` reaches to the top.
pub fn bars(
    out: *std.Io.Writer,
    depth: Depth,
    colors: []const Color,
    lines: usize,
    wide: usize,
    most: f32,
    numbers: []const f32,
) !void {
    for (0..lines) |y| {
        const below = 8 * (lines - 1 - y); // eighths under this line
        for (numbers, 0..) |number, i| {
            const all: f32 = @floatFromInt(8 * lines);
            const eighths: usize = @intFromFloat(@round(std.math.clamp(number / most, 0, 1) * all));
            try palette.change(out, depth, .text, colors[i % colors.len]);
            for (0..wide) |_| try out.writeAll(blocks[@min(eighths -| below, 8)]);
            try palette.reset(out, depth);
            try out.writeByte(' ');
        }
        try out.writeByte('\n');
    }
}

/// The smallest chart of all: one character for each number.
pub fn spark(out: *std.Io.Writer, numbers: []const f32) !void {
    if (numbers.len == 0) return;
    const low = std.mem.min(f32, numbers);
    const high = std.mem.max(f32, numbers);
    for (numbers) |number| {
        const part = if (high > low) (number - low) / (high - low) else 0.5;
        try out.writeAll(blocks[1 + @as(usize, @intFromFloat(@round(7 * part)))]);
    }
}
// #endregion bars

// #region test
test "a ring keeps the last ones, in order" {
    var ring: Ring(4) = .{};
    var buffer: [4]f32 = undefined;
    try std.testing.expectEqual(0, ring.all(&buffer).len);
    for (0..3) |i| ring.push(@floatFromInt(i));
    try std.testing.expectEqualSlices(f32, &.{ 0, 1, 2 }, ring.all(&buffer));
    for (3..10) |i| ring.push(@floatFromInt(i));
    try std.testing.expectEqualSlices(f32, &.{ 6, 7, 8, 9 }, ring.all(&buffer));
}

test "round numbers on the axis" {
    const Case = struct { numbers: []const f32, low: f32, high: f32, step: f32 };
    for ([_]Case{
        .{ .numbers = &.{ 3, 97 }, .low = 0, .high = 100, .step = 20 },
        .{ .numbers = &.{ 0.12, 0.31 }, .low = 0.1, .high = 0.35, .step = 0.05 },
        .{ .numbers = &.{ -7, 12 }, .low = -10, .high = 15, .step = 5 },
        .{ .numbers = &.{ 5, 5, 5 }, .low = 4, .high = 6, .step = 0.5 },
        .{ .numbers = &.{}, .low = 0, .high = 1, .step = 1 },
    }) |case| {
        const axis: Axis = .of(case.numbers, 5);
        try std.testing.expectApproxEqAbs(case.low, axis.low, 1e-5);
        try std.testing.expectApproxEqAbs(case.high, axis.high, 1e-5);
        try std.testing.expectApproxEqAbs(case.step, axis.step, 1e-5);
    }
}

test "a line that rises, with its numbers" {
    var text: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer text.deinit();
    try line(std.testing.allocator, &text.writer, .none, .{ .columns = 4, .lines = 2 }, .of(&.{ 0, 10 }, 1), &.{ 0, 10 }, 2);
    try std.testing.expectEqualStrings("     10 ┤⠀⠀⡠⠊\n      0 ┤⡠⠊⠀⠀\n", text.written());
}

test "bars and sparks" {
    var text: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer text.deinit();
    try bars(&text.writer, .none, &.{.{ .r = 0, .g = 0, .b = 0 }}, 2, 1, 16, &.{ 0, 4, 8, 13, 16, 99 });
    try std.testing.expectEqualStrings("      ▅ █ █ \n  ▄ █ █ █ █ \n", text.written());
    text.clearRetainingCapacity();
    try spark(&text.writer, &.{ 1, 2, 4, 8 });
    try std.testing.expectEqualStrings("▁▂▄█", text.written());
}
// #endregion test
