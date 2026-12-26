//! Follows a file that another program is still writing.

const std = @import("std");

// #region number
/// The number after `word`, or without a word the last one in the line.
pub fn numberIn(line: []const u8, word: ?[]const u8) ?f32 {
    var parts = std.mem.tokenizeAny(u8, line, " \t\r,;:=|()[]{}\"%");
    var found: ?f32 = null;
    var next = word == null;
    while (parts.next()) |part| {
        if (word) |some| if (std.mem.eql(u8, part, some)) {
            next = true;
            continue;
        };
        if (!next) continue;
        found = std.fmt.parseFloat(f32, part) catch continue;
        if (word != null) return found;
    }
    return found;
}
// #endregion number

// #region follow
pub const Follow = struct {
    file: std.Io.File,
    /// Up to here, all lines have been read.
    at: u64 = 0,

    pub const Lines = struct {
        text: []const u8,
        /// The file has become shorter: someone has started it again.
        again: bool = false,
    };

    /// The whole lines that have come since the last time, as far as they fit. A line that isn't finished yet waits.
    pub fn read(follow: *Follow, io: std.Io, buffer: []u8) !Lines {
        const again = try follow.file.length(io) < follow.at;
        if (again) follow.at = 0;
        const text = buffer[0..try follow.file.readPositionalAll(io, buffer, follow.at)];
        const end = if (std.mem.lastIndexOfScalar(u8, text, '\n')) |i| i + 1 else
            // A line that's longer than the whole buffer can't be a number. Go on after it.
            if (text.len == buffer.len) text.len else 0;
        follow.at += end;
        return .{ .text = text[0..end], .again = again };
    }
};
// #endregion follow

// #region test
test "which number?" {
    const line = "step 120: loss 0.0312, w 2.013, b=4.5";
    try std.testing.expectEqual(0.0312, numberIn(line, "loss"));
    try std.testing.expectEqual(4.5, numberIn(line, null));
    try std.testing.expectEqual(120, numberIn(line, "step"));
    try std.testing.expectEqual(null, numberIn(line, "speed"));
    try std.testing.expectEqual(null, numberIn("Training starts.", null));
    try std.testing.expect(std.math.isNan(numberIn("loss: nan", "loss").?));
}

test "half a line waits until the rest comes, and a shorter file starts again" {
    const io = std.testing.io;
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const file = try tmp.dir.createFile(io, "log", .{ .read = true });
    defer file.close(io);
    var follow: Follow = .{ .file = file };
    var buffer: [64]u8 = undefined;

    try file.writePositionalAll(io, "loss 1\nloss 0.", 0);
    try std.testing.expectEqualStrings("loss 1\n", (try follow.read(io, &buffer)).text);
    try std.testing.expectEqualStrings("", (try follow.read(io, &buffer)).text);
    try file.writePositionalAll(io, "5\n", 14);
    try std.testing.expectEqualStrings("loss 0.5\n", (try follow.read(io, &buffer)).text);

    try file.setLength(io, 0);
    try file.writePositionalAll(io, "loss 9\n", 0);
    const lines = try follow.read(io, &buffer);
    try std.testing.expect(lines.again);
    try std.testing.expectEqualStrings("loss 9\n", lines.text);
}
// #endregion test
