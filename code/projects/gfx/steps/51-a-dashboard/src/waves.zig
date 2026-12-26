//! A small app with three panels: choose a wave, and see what it does.

const std = @import("std");
const chart = @import("chart.zig");
const ease = @import("ease.zig");
const Key = @import("keys.zig").Key;
const panel = @import("panel.zig");
const Area = panel.Area;
const Screen = @import("screen.zig").Screen;

// #region layout
/// Where each panel is. In a small window, one of them has to go.
pub const Layout = struct {
    kind: Area,
    chart: Area,
    numbers: ?Area,
    help: Area,

    pub fn of(width: usize, height: usize) Layout {
        const rest, const help = (Area{ .width = width, .height = height }).footer(1);
        const kind, const right = rest.split(.across, 2, if (width >= 60) .{ 1, 3 } else .{ 1, 2 });
        if (height < 16) return .{ .kind = kind, .chart = right, .numbers = null, .help = help };
        const above, const below = right.split(.down, 2, .{ 2, 1 });
        return .{ .kind = kind, .chart = above, .numbers = below, .help = help };
    }
};
// #endregion layout

// #region app
pub const Waves = struct {
    pub const Focus = enum { kind, chart, numbers };
    const Kind = enum { sine, square, saw, triangle };

    focus: Focus = .kind,
    kind: Kind = .sine,
    /// Rounds in ten seconds.
    speed: f32 = 4,
    high: f32 = 5,
    /// How far round, from 0 to 1.
    round: f32 = 0,
    ring: chart.Ring(room) = .{},
    axis: chart.Axis = .{ .low = -5, .high = 5, .step = 2 },
    done: bool = false,

    const room = 120;

    pub fn press(waves: *Waves, key: Key) void {
        switch (key) {
            .char => |c| switch (c) {
                'q', 0x03 => waves.done = true, // 3 is Ctrl+C
                '\t' => waves.focus = next(Focus, waves.focus, 1),
                else => {},
            },
            .right => waves.focus = next(Focus, waves.focus, 1),
            .left => waves.focus = next(Focus, waves.focus, -1),
            // The same keys do something else in each panel.
            .up => waves.change(1),
            .down => waves.change(-1),
            .escape => {},
        }
    }

    fn change(waves: *Waves, by: i32) void {
        const some: f32 = @floatFromInt(by);
        switch (waves.focus) {
            .kind => waves.kind = next(Kind, waves.kind, -by), // up is the one before
            .chart => waves.speed = std.math.clamp(waves.speed + some, 1, 20),
            .numbers => waves.high = std.math.clamp(waves.high + some, 1, 100),
        }
    }

    /// The next one, and after the last comes the first.
    fn next(comptime T: type, now: T, by: i32) T {
        const count: i32 = std.enums.values(T).len;
        return @fromBackingInt(@intCast(@mod(@as(i32, @backingInt(now)) + by, count)));
    }

    pub fn step(waves: *Waves, seconds: f32) void {
        waves.round = @mod(waves.round + waves.speed / 10 * seconds, 1);
        const t = waves.round;
        waves.ring.push(waves.high * switch (waves.kind) {
            .sine => @sin(t * std.math.tau),
            .square => @as(f32, if (t < 0.5) 1 else -1),
            .saw => 2 * t - 1,
            .triangle => 1 - 4 * @abs(t - 0.5),
        });
        var buffer: [room]f32 = undefined;
        const goal: chart.Axis = .of(waves.ring.all(&buffer), 4);
        const part = ease.approach(seconds, 0.2);
        waves.axis = .{
            .low = ease.mix(waves.axis.low, goal.low, part),
            .high = ease.mix(waves.axis.high, goal.high, part),
            .step = goal.step,
        };
    }
    // #endregion app

    // #region draw
    pub fn draw(waves: *Waves, gpa: std.mem.Allocator, screen: Screen) !void {
        const look: panel.Look = .{};
        screen.clear(look.behind);
        const layout: Layout = .of(screen.width, screen.height);
        // The window has become too small for this panel, so the focus goes on to one that you can see.
        if (layout.numbers == null and waves.focus == .numbers) waves.focus = .kind;

        const list = panel.border(screen, layout.kind, " wave ", waves.focus == .kind, look);
        for (std.enums.values(Kind), 0..) |kind, i| {
            const picked = kind == waves.kind;
            panel.write(screen, list, i, if (picked) ">" else " ", look.bright, look);
            screen.writeAtMost(list.column + 2, list.line + i, list.width -| 2, if (i < list.height) @tagName(kind) else "", if (picked) look.text else look.dim, look.behind);
        }

        var buffer: [room]f32 = undefined;
        const numbers = waves.ring.all(&buffer);
        const inside = panel.border(screen, layout.chart, " chart ", waves.focus == .chart, look);
        try panel.plot(gpa, screen, inside, waves.axis, numbers, room, look);

        if (layout.numbers) |area| {
            const below = panel.border(screen, area, " numbers ", waves.focus == .numbers, look);
            var text: [64]u8 = undefined;
            const now = if (numbers.len > 0) numbers[numbers.len - 1] else 0;
            for ([_][]const u8{ "now", "high", "speed" }, [_]f32{ now, waves.high, waves.speed }, 0..) |name, number, i| {
                panel.write(screen, below, i, std.fmt.bufPrint(&text, "{s:<6} {d:>7.2}", .{ name, number }) catch "", look.text, look);
            }
        }
        const help = switch (waves.focus) {
            .kind => "tab next panel  up/down another wave  q quits",
            .chart => "tab next panel  up/down faster, slower  q quits",
            .numbers => "tab next panel  up/down higher, lower  q quits",
        };
        panel.write(screen, layout.help, 0, help, look.dim, look);
    }
};
// #endregion draw

// #region test
fn overlap(a: Area, b: Area) bool {
    return a.column < b.column + b.width and b.column < a.column + a.width and
        a.line < b.line + b.height and b.line < a.line + a.height;
}

test "at 80 x 24 and at 40 x 10, all panels fit and none covers another" {
    for ([_][2]usize{ .{ 80, 24 }, .{ 40, 10 }, .{ 200, 60 }, .{ 7, 3 } }) |size| {
        const layout: Layout = .of(size[0], size[1]);
        var areas: [4]Area = undefined;
        var count: usize = 0;
        for ([_]?Area{ layout.kind, layout.chart, layout.numbers, layout.help }) |some| {
            areas[count] = some orelse continue;
            count += 1;
        }
        var filled: usize = 0;
        for (areas[0..count], 0..) |a, i| {
            for (areas[0..i]) |b| try std.testing.expect(!overlap(a, b));
            filled += a.width * a.height;
        }
        // No gap either.
        try std.testing.expectEqual(size[0] * size[1], filled);
    }
}

test "tab goes round, and the arrows do what the panel says" {
    var waves: Waves = .{};
    waves.press(.down);
    try std.testing.expectEqual(.square, waves.kind);
    waves.press(.{ .char = '\t' });
    waves.press(.up);
    try std.testing.expectEqual(5, waves.speed);
    waves.press(.{ .char = '\t' });
    waves.press(.down);
    try std.testing.expectEqual(4, waves.high);
    waves.press(.{ .char = '\t' });
    try std.testing.expectEqual(.kind, waves.focus);
    waves.press(.left);
    try std.testing.expectEqual(.numbers, waves.focus);
}

test "in a small window, the focus never hides" {
    const gpa = std.testing.allocator;
    const screen: Screen = try .init(gpa, 40, 10, .{ .r = 0, .g = 0, .b = 0 });
    defer screen.deinit(gpa);
    var waves: Waves = .{ .focus = .numbers };
    waves.step(0.04);
    try waves.draw(gpa, screen);
    try std.testing.expectEqual(.kind, waves.focus);
}
// #endregion test
