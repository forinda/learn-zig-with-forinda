//! Watch a network while it learns, or the log of any other program.

const std = @import("std");
const chart = @import("chart.zig");
const Follow = @import("follow.zig").Follow;
const numberIn = @import("follow.zig").numberIn;
const Key = @import("keys.zig").Key;
const painter_ = @import("painter.zig");
const Painter = painter_.Painter;
const panel = @import("panel.zig");
const Area = panel.Area;
const Picture = @import("picture.zig").Picture;
const progress = @import("progress.zig");
const Record = @import("record.zig").Record;
const resize = @import("resize.zig");
const Screen = @import("screen.zig").Screen;

const look: panel.Look = .{};

// #region layout
/// Where each panel is. What matters most stays longest: the chart.
pub const Layout = struct {
    goal: ?Area = null,
    painting: ?Area = null,
    chart: Area,
    state: ?Area = null,
    help: Area,

    pub fn of(width: usize, height: usize, pictures: bool) Layout {
        const rest, const help = (Area{ .width = width, .height = height }).footer(1);
        var layout: Layout = .{ .chart = rest, .help = help };
        if (pictures and height >= 18) {
            const above, layout.chart = rest.split(.down, 2, .{ 3, 2 });
            if (width >= 50) {
                layout.goal, layout.painting = above.split(.across, 2, .{ 1, 1 });
            } else layout.painting = above;
        }
        if (width >= 60) {
            layout.chart, layout.state = layout.chart.split(.across, 2, .{ 3, 2 });
        } else if (layout.chart.height >= 12) {
            layout.chart, layout.state = layout.chart.footer(7);
        }
        return layout;
    }
};
// #endregion layout

// #region curve
/// The whole record in an area. With `tens`, each way up is ten times as much.
fn curve(gpa: std.mem.Allocator, screen: Screen, area: Area, record: *const Record, tens: bool) !void {
    var buffer: [256]f32 = undefined;
    const numbers = buffer[0..record.len];
    @memcpy(numbers, record.all());
    // There's no logarithm of 0, or of anything below it.
    const can = numbers.len > 0 and std.mem.min(f32, numbers) > 0;
    if (tens and can) for (numbers) |*n| {
        n.* = @log10(n.*);
    };
    const axis: chart.Axis = if (tens and can) .ofTens(numbers) else .of(numbers, 4);
    try panel.plot(gpa, screen, area, axis, numbers, numbers.len, look);
}
// #endregion curve

// #region training
pub const Training = struct {
    gpa: std.mem.Allocator,
    photos: []const Picture,
    which: usize = 0,
    random: *std.Random.DefaultPrng,
    painter: Painter,
    lesson: painter_.Lesson,
    record: Record = .{},
    rounds: progress.Progress = .{ .total = 5000 },
    rate: usize = 2,
    paused: bool = false,
    broken: bool = false,
    tens: bool = true,
    done: bool = false,

    const rates = [_]f32{ 0.003, 0.01, 0.03, 0.1, 0.3 };
    /// How long it learns between two pictures. The rest of the time is for drawing, and for the other programs.
    const work_ms = 20;

    pub fn init(gpa: std.mem.Allocator, photos: []const Picture, random: *std.Random.DefaultPrng) !Training {
        const goal = try small(gpa, photos[0]);
        errdefer goal.deinit(gpa);
        return .{
            .gpa = gpa,
            .photos = photos,
            .random = random,
            .painter = .init(random.random()),
            .lesson = try .init(gpa, goal, random.random()),
        };
    }

    pub fn deinit(training: *Training) void {
        training.lesson.goal.deinit(training.gpa);
        training.lesson.deinit(training.gpa);
    }

    /// The network only ever sees this: a picture with at most 32 pixels on each side.
    fn small(gpa: std.mem.Allocator, photo: Picture) !Picture {
        const width, const height = fit(photo, 32, 32);
        return resize.average(gpa, photo, width, height);
    }

    pub fn press(training: *Training, key: Key) !void {
        switch (key) {
            .up => training.rate = @min(training.rate + 1, rates.len - 1),
            .down => training.rate -|= 1,
            .char => |c| switch (c) {
                'q', 0x03 => training.done = true,
                ' ' => training.paused = !training.paused,
                'l' => training.tens = !training.tens,
                'r' => training.again(),
                'n' => {
                    const next = (training.which + 1) % training.photos.len;
                    const goal = try small(training.gpa, training.photos[next]);
                    errdefer goal.deinit(training.gpa);
                    const lesson: painter_.Lesson = try .init(training.gpa, goal, training.random.random());
                    training.deinit();
                    training.lesson = lesson;
                    training.which = next;
                    training.again();
                },
                else => {},
            },
            else => {},
        }
    }

    /// A new network that knows nothing.
    fn again(training: *Training) void {
        training.painter = .init(training.random.random());
        training.lesson.at = 0;
        training.lesson.sum = 0;
        training.record = .{};
        training.rounds = .{ .total = training.rounds.total };
        training.broken = false;
        training.paused = false;
    }

    /// Learns for a moment, and stops in time for the next frame.
    pub fn step(training: *Training, io: std.Io, seconds: f32) !void {
        const start: std.Io.Timestamp = .now(io, .awake);
        const before = training.rounds.done;
        while (training.learning()) {
            training.round();
            if (start.durationTo(.now(io, .awake)).toMilliseconds() >= work_ms) break;
        }
        const count: f32 = @floatFromInt(training.rounds.done - before);
        if (count > 0) training.rounds.speed.add(count, seconds);
    }

    fn learning(training: Training) bool {
        return !training.paused and !training.broken and training.rounds.done < training.rounds.total;
    }

    /// Each pixel once.
    pub fn round(training: *Training) void {
        const wrong = while (true) {
            if (training.lesson.step(&training.painter, rates[training.rate])) |wrong| break wrong;
        };
        training.record.push(wrong);
        training.rounds.done += 1;
        // The weights have grown beyond all numbers, and there's no way back.
        if (!std.math.isFinite(wrong)) training.broken = true;
    }
    // #endregion training

    // #region draw
    pub fn draw(training: *Training, screen: Screen) !void {
        screen.clear(look.behind);
        const layout: Layout = .of(screen.width, screen.height, true);
        const photo = training.photos[training.which];
        if (layout.goal) |area| {
            const inside = panel.border(screen, area, " the goal ", false, look);
            try show(training.gpa, screen, inside, photo, null);
        }
        if (layout.painting) |area| {
            const inside = panel.border(screen, area, " what the network paints ", true, look);
            try show(training.gpa, screen, inside, photo, training.painter);
        }
        const title = if (training.tens) " how wrong, in tens " else " how wrong ";
        try curve(training.gpa, screen, panel.border(screen, layout.chart, title, false, look), &training.record, training.tens);
        if (layout.state) |area| try training.state(screen, area);
        panel.write(screen, layout.help, 0, "space pause  up/down rate  n next  r again  l scale  q quit", look.dim, look);
    }

    fn state(training: *Training, screen: Screen, area: Area) !void {
        const rounds = &training.rounds;
        const word = if (training.broken)
            " broken "
        else if (training.paused)
            " paused "
        else if (rounds.done == rounds.total)
            " done "
        else
            " learning ";
        const inside = panel.border(screen, area, word, training.broken, look);
        var buffer: [512]u8 = undefined;
        var out: std.Io.Writer = .fixed(&buffer);
        try progress.bar(&out, rounds.part(), @min(inside.width -| 5, 60));
        try out.print(" {d:>3}%\n", .{@as(u32, @intFromFloat(100 * rounds.part()))});
        try out.print("wrong  {d:.5}\n", .{training.record.last orelse 0});
        try out.print("rate   {d}\n", .{rates[training.rate]});
        try out.print("round  {d} of {d}\n", .{ rounds.done, rounds.total });
        if (training.broken) {
            try out.writeAll("lower the rate, then press r");
        } else if (rounds.speed.now) |speed| try out.print("speed  {d:.0} a second\n", .{speed});
        if (!training.broken) if (rounds.left()) |left| {
            try out.writeAll("left   ");
            try progress.duration(&out, left);
        };
        lines(screen, inside, out.buffered());
    }
};

/// A photo, or how the network paints it. It can answer for any place, so its painting is as sharp as you like.
fn show(gpa: std.mem.Allocator, screen: Screen, area: Area, photo: Picture, painter: ?Painter) !void {
    if (area.width < 2 or area.height < 1) return;
    // `@min` with 24 gives a type that ends at 31, and twice as much wouldn't fit. So double it first.
    const width, const height = fit(photo, @min(area.width, 64), @min(2 * area.height, 48));
    const picture: Picture = if (painter) |some| blk: {
        const picture: Picture = try .init(gpa, width, height, look.behind);
        some.paint(picture);
        break :blk picture;
    } else try resize.average(gpa, photo, width, height);
    defer picture.deinit(gpa);
    screen.picture(area.column + (area.width - width) / 2, area.line + (area.height - height / 2) / 2, picture);
}

/// The largest size with the same shape that fits. Its height is even, since a line has two pixels.
fn fit(photo: Picture, width: usize, height: usize) [2]u31 {
    const wide: f32 = @floatFromInt(photo.width);
    const high: f32 = @floatFromInt(photo.height);
    const times = @min(@as(f32, @floatFromInt(width)) / wide, @as(f32, @floatFromInt(height)) / high);
    return .{
        @intFromFloat(@max(@floor(wide * times + 0.01), 1)),
        2 * @as(u31, @intFromFloat(@max(@floor(high * times / 2 + 0.01), 1))),
    };
}

fn lines(screen: Screen, area: Area, text: []const u8) void {
    var each = std.mem.splitScalar(u8, text, '\n');
    var i: usize = 0;
    while (each.next()) |line| : (i += 1) panel.write(screen, area, i, line, look.text, look);
}
// #endregion draw

// #region watching
/// The numbers in a log that another program is writing.
pub const Watching = struct {
    gpa: std.mem.Allocator,
    name: []const u8,
    word: ?[]const u8,
    follow: Follow,
    record: Record = .{},
    least: f32 = std.math.inf(f32),
    most: f32 = -std.math.inf(f32),
    /// Seconds since the last number came.
    quiet: f32 = 0,
    paused: bool = false,
    tens: bool = false,
    done: bool = false,

    pub fn press(watching: *Watching, key: Key) !void {
        if (key == .char) switch (key.char) {
            'q', 0x03 => watching.done = true,
            ' ' => watching.paused = !watching.paused,
            'l' => watching.tens = !watching.tens,
            else => {},
        };
    }

    pub fn step(watching: *Watching, io: std.Io, seconds: f32) !void {
        watching.quiet += seconds;
        if (watching.paused) return;
        var buffer: [65536]u8 = undefined;
        // An old log can be long. Read it in a few frames, and not all in one.
        for (0..8) |_| {
            const new = try watching.follow.read(io, &buffer);
            if (new.again) {
                watching.record = .{};
                watching.least = std.math.inf(f32);
                watching.most = -std.math.inf(f32);
            }
            if (new.text.len == 0) return;
            var each = std.mem.splitScalar(u8, new.text, '\n');
            while (each.next()) |line| {
                const number = numberIn(line, watching.word) orelse continue;
                watching.record.push(number);
                watching.quiet = 0;
                if (!std.math.isFinite(number)) continue;
                watching.least = @min(watching.least, number);
                watching.most = @max(watching.most, number);
            }
        }
    }

    pub fn draw(watching: *Watching, screen: Screen) !void {
        screen.clear(look.behind);
        const layout: Layout = .of(screen.width, screen.height, false);
        try curve(watching.gpa, screen, panel.border(screen, layout.chart, watching.name, true, look), &watching.record, watching.tens);
        if (layout.state) |area| {
            const inside = panel.border(screen, area, if (watching.paused) " paused " else " watching ", false, look);
            var buffer: [512]u8 = undefined;
            var out: std.Io.Writer = .fixed(&buffer);
            if (watching.record.last) |last| {
                try out.print("newest  {d:.5}\nleast   {d:.5}\nmost    {d:.5}\n", .{ last, watching.least, watching.most });
                try out.print("count   {d}\nquiet   ", .{watching.record.count});
                try progress.duration(&out, watching.quiet);
            } else try out.writeAll("no number yet");
            lines(screen, inside, out.buffered());
        }
        panel.write(screen, layout.help, 0, "space pause  l scale  q quit", look.dim, look);
    }
};
// #endregion watching

// #region test
test "the panels fill the window at every size" {
    for (1..120) |width| for (1..50) |height| for ([_]bool{ false, true }) |pictures| {
        const layout: Layout = .of(width, height, pictures);
        var filled: usize = 0;
        for ([_]?Area{ layout.goal, layout.painting, layout.chart, layout.state, layout.help }) |some| {
            const area = some orelse continue;
            try std.testing.expect(area.column + area.width <= width and area.line + area.height <= height);
            filled += area.width * area.height;
        }
        try std.testing.expectEqual(width * height, filled);
    };
}

const coins = @import("coins.zig");
const Color = @import("color.zig").Color;

test "every key at every size, and nothing crashes or leaks" {
    const gpa = std.testing.allocator;
    const photo = try coins.photo(gpa, 1, 0);
    defer photo.deinit(gpa);
    const tall: Picture = try .init(gpa, 3, 40, .{ .r = 200, .g = 0, .b = 0 });
    defer tall.deinit(gpa);
    var random: std.Random.DefaultPrng = .init(51);
    var training: Training = try .init(gpa, &.{ photo, tall }, &random);
    defer training.deinit();
    const keys = [_]Key{ .up, .{ .char = 'n' }, .{ .char = 'l' }, .down, .{ .char = ' ' }, .{ .char = 'r' }, .escape };
    for ([_]usize{ 1, 7, 30, 55, 80, 200 }) |width| for ([_]usize{ 1, 2, 9, 18, 24, 70 }, 0..) |height, i| {
        const screen: Screen = try .init(gpa, width, height, look.behind);
        defer screen.deinit(gpa);
        try training.press(keys[i]);
        training.round();
        try training.draw(screen);
    };
    try training.press(.{ .char = 0x03 });
    try std.testing.expect(training.done);
}

test "a rate that's too high breaks it, and r repairs it" {
    const gpa = std.testing.allocator;
    const photo = try coins.photo(gpa, 1, 0);
    defer photo.deinit(gpa);
    var random: std.Random.DefaultPrng = .init(51);
    var training: Training = try .init(gpa, &.{photo}, &random);
    defer training.deinit();
    training.rate = Training.rates.len - 1;
    for (0..5) |_| if (!training.broken) training.round();
    try std.testing.expect(training.broken);
    const screen: Screen = try .init(gpa, 80, 24, look.behind);
    defer screen.deinit(gpa);
    try training.draw(screen);
    training.rate = 2;
    try training.press(.{ .char = 'r' });
    training.round();
    try std.testing.expect(!training.broken);
}
// #endregion test
