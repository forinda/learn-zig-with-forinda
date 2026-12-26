//! Pixel art in a file: a small text that you can read, and change by hand.

const std = @import("std");
const Color = @import("color.zig").Color;
const film_ = @import("film.zig");
const Film = film_.Film;
const Picture = @import("picture.zig").Picture;
const sprite_ = @import("sprite.zig");
const Palette = sprite_.Palette;

pub const Art = struct {
    film: Film,
    palette: Palette,
    /// Milliseconds for each frame.
    each: u64 = 150,
    loop: film_.Loop = .round,

    /// What fits into the editor.
    pub const max_width = 24;
    pub const max_height = 16;
    pub const max_frames = 8;
    pub const max_colors = 8;

    // #region write
    pub fn write(art: Art, out: *std.Io.Writer) !void {
        try out.print("pixel art 1\nsize {d} {d}\n", .{ art.film.sheet.width, art.film.height });
        try out.print("each {d}\nloop {s}\n", .{ art.each, @tagName(art.loop) });
        for (art.palette.marks, art.palette.colors) |mark, color| try out.print("color {c} {f}\n", .{ mark, color });
        try out.writeAll("rows\n");
        for (0..art.film.count()) |i| {
            if (i > 0) try out.writeAll("\n");
            try art.film.frame(i).write(out);
        }
    }
    // #endregion write

    // #region parse
    /// Everything it returns is from `arena`. There's always room for `max_frames`.
    pub fn parse(arena: std.mem.Allocator, text: []const u8) !Art {
        // Empty lines don't count, and a line may also end as on Windows.
        var lines = std.mem.tokenizeAny(u8, text, "\r\n");
        if (!std.mem.eql(u8, lines.next() orelse "", "pixel art 1")) return error.NotPixelArt;

        var art: Art = .{ .film = undefined, .palette = undefined };
        var size: ?struct { u31, u31 } = null;
        var marks: std.ArrayList(u8) = .empty;
        var colors: std.ArrayList(Color) = .empty;
        while (lines.next()) |line| {
            var words = std.mem.tokenizeScalar(u8, line, ' ');
            const name = std.meta.stringToEnum(enum { size, each, loop, color, rows }, words.next() orelse "") orelse
                return error.UnknownWord;
            switch (name) {
                .size => size = .{ try number(words.next(), max_width), try number(words.next(), max_height) },
                .each => art.each = try number(words.next(), 1000),
                .loop => art.loop = std.meta.stringToEnum(film_.Loop, words.next() orelse "") orelse return error.UnknownLoop,
                .color => {
                    const mark = words.next() orelse return error.UnknownMark;
                    const taken = std.mem.indexOfScalar(u8, marks.items, mark[0]) != null;
                    if (mark.len != 1 or mark[0] == sprite_.clear or taken) return error.UnknownMark;
                    if (marks.items.len == max_colors) return error.TooManyColors;
                    try marks.append(arena, mark[0]);
                    try colors.append(arena, try Color.parse(words.next() orelse ""));
                },
                .rows => break,
            }
        }
        if (marks.items.len == 0) return error.NoColors;
        art.palette = .{ .marks = marks.items, .colors = colors.items };

        const width, const height = size orelse return error.NoSize;
        art.film = try .init(arena, width, height, max_frames);
        var row: usize = 0;
        while (lines.next()) |line| : (row += 1) {
            if (line.len != width) return error.RowsNotEquallyLong;
            if (row == art.film.sheet.height) return error.TooManyRows;
            for (line) |mark| if (mark != sprite_.clear and art.palette.colorOf(mark) == null) return error.UnknownMark;
            @memcpy(art.film.sheet.marks[row * width ..][0..width], line);
        }
        if (row % height != 0) return error.RowsMissing;
        return art;
    }

    /// From 1 to `most`.
    fn number(word: ?[]const u8, most: u31) !u31 {
        const some = std.fmt.parseInt(u31, word orelse "", 10) catch return error.NotANumber;
        return if (some == 0 or some > most) error.NumberOutOfRange else some;
    }
    // #endregion parse

    // #region file
    pub fn load(arena: std.mem.Allocator, io: std.Io, dir: std.Io.Dir, path: []const u8) !Art {
        return parse(arena, try dir.readFileAlloc(io, path, arena, .limited(64 * 1024)));
    }

    /// First into a file beside it, which then takes the old one's place. So there's never half a drawing.
    pub fn save(art: Art, gpa: std.mem.Allocator, io: std.Io, dir: std.Io.Dir, path: []const u8) !void {
        var text: std.Io.Writer.Allocating = .init(gpa);
        defer text.deinit();
        try art.write(&text.writer);
        const beside = try std.mem.concat(gpa, u8, &.{ path, ".tmp" });
        defer gpa.free(beside);
        try dir.writeFile(io, .{ .sub_path = beside, .data = text.written() });
        try dir.rename(beside, dir, path, io);
    }
    // #endregion file

    // #region picture
    /// All frames side by side, on `paper`. Each pixel gets `times` pixels wide and high.
    pub fn picture(art: Art, gpa: std.mem.Allocator, times: u31, paper: Color) !Picture {
        const width = art.film.sheet.width;
        const frames: u31 = @intCast(art.film.count());
        const all: Picture = try .init(gpa, width * frames * times, art.film.height * times, paper);
        for (all.colors, 0..) |*color, i| {
            const x = i % all.width / times;
            const y = i / all.width / times;
            const mark = art.film.frame(x / width).marks[y * width + x % width];
            color.* = art.palette.colorOf(mark) orelse paper;
        }
        return all;
    }
    // #endregion picture
};

// #region test
const small =
    \\pixel art 1
    \\size 3 2
    \\each 80
    \\loop back_and_forth
    \\color r #d23c32
    \\color w #f5f3ea
    \\rows
    \\r..
    \\.w.
    \\
    \\.r.
    \\..w
    \\
;

test "from text to art, and back to the same text" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const art: Art = try .parse(arena.allocator(), small);
    try std.testing.expectEqual(2, art.film.count());
    try std.testing.expectEqualStrings(".r...w", art.film.frame(1).marks);
    var out: std.Io.Writer.Allocating = .init(arena.allocator());
    try art.write(&out.writer);
    try std.testing.expectEqualStrings(small, out.written());
}

test "each mistake has a name" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const start = "pixel art 1\nsize 2 2\ncolor r #ff0000\nrows\n";
    const rows = "rr\nrr\nrr\n" ++ "rr\nrr\nrr\n" ++ "rr\nrr\nrr\n" ++ "rr\nrr\nrr\n" ++ "rr\nrr\nrr\n" ++ "rr\nrr\n";
    for ([_]struct { []const u8, anyerror }{
        .{ "", error.NotPixelArt },
        .{ "a letter to my aunt", error.NotPixelArt },
        .{ "pixel art 1\nsize 2 2\nrows\n", error.NoColors },
        .{ "pixel art 1\ncolor r #ff0000\nrows\n", error.NoSize },
        .{ "pixel art 1\nsize 2\n", error.NotANumber },
        .{ "pixel art 1\nsize 2 -2\n", error.NotANumber },
        .{ "pixel art 1\nsize 2 5000000\n", error.NumberOutOfRange },
        .{ "pixel art 1\ncolor r red\n", error.NotAColor },
        .{ "pixel art 1\ncolor . #ff0000\n", error.UnknownMark },
        .{ "pixel art 1\nsmell roses\n", error.UnknownWord },
        .{ start ++ "rr\nr\n", error.RowsNotEquallyLong },
        .{ start ++ "rr\nrx\n", error.UnknownMark },
        .{ start ++ "rr\n", error.RowsMissing },
        .{ start ++ rows, error.TooManyRows },
    }) |case| try std.testing.expectError(case[1], Art.parse(arena.allocator(), case[0]));
}

test "saved and loaded, it's the same, and nothing is left beside it" {
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const art: Art = try .parse(arena.allocator(), small);
    try art.save(std.testing.allocator, io, tmp.dir, "my.art");
    const again: Art = try .load(arena.allocator(), io, tmp.dir, "my.art");
    try std.testing.expectEqualStrings(art.film.sheet.marks, again.film.sheet.marks);
    try std.testing.expectError(error.FileNotFound, tmp.dir.readFileAlloc(io, "my.art.tmp", arena.allocator(), .unlimited));
}

test "three times as large, and a pixel is a square" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const art: Art = try .parse(arena.allocator(), small);
    const white: Color = .{ .r = 255, .g = 255, .b = 255 };
    const all = try art.picture(arena.allocator(), 3, white);
    try std.testing.expectEqual(18, all.width);
    try std.testing.expectEqual(6, all.height);
    var red: usize = 0;
    for (all.colors) |color| red += @intFromBool(color.r == 0xd2);
    try std.testing.expectEqual(2 * 9, red);
    try std.testing.expectEqual(white, all.at(.{ .x = 3, .y = 2 }).?.*);
}

test "the rider that comes with it is proper art" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const art: Art = try .parse(arena.allocator(), @embedFile("rider.art"));
    try std.testing.expectEqual(2, art.film.count());
}
// #endregion test
