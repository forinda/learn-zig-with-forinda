//! Talking to a terminal: escape codes that move the cursor, clear, colour and hide things.

const std = @import("std");

const Screen = @import("screen.zig").Screen;

// #region codes
// Every code starts with ESC (byte 27, "\x1b") and `[`: the terminal reads what follows as an instruction, not text.
pub const home = "\x1b[H"; // cursor to the top-left
pub const clear_screen = "\x1b[2J"; // blank the whole screen
pub const clear_line = "\x1b[K"; // blank from the cursor to the end of its line
pub const hide_cursor = "\x1b[?25l";
pub const show_cursor = "\x1b[?25h";
pub const yellow = "\x1b[33m";
pub const bold_green = "\x1b[1;32m";
pub const reset = "\x1b[0m"; // back to plain text
// #endregion codes

// #region write-frame
/// Which letters to colour.
pub const Colours = struct { you: u8, leader: u8 };

/// Writes `screen` over what's on the terminal: from the top-left, each row then "clear the rest of this line"
/// (so a shorter row leaves nothing of the last frame behind), you in yellow and the leader in bold green.
/// One frame, written in one go: no flicker of a half-drawn screen.
pub fn writeFrame(w: *std.Io.Writer, screen: *const Screen, colours: Colours) !void {
    try w.writeAll(home);
    for (0..screen.height) |y| {
        for (screen.row(y)) |cell| {
            if (cell == colours.you) {
                try w.print(yellow ++ "{c}" ++ reset, .{cell});
            } else if (cell == colours.leader) {
                try w.print(bold_green ++ "{c}" ++ reset, .{cell});
            } else try w.writeByte(cell);
        }
        try w.writeAll(clear_line ++ "\n");
    }
}
// #endregion write-frame

// #region tests
test "a frame starts at the top-left and clears each line it writes" {
    var screen: Screen = try .init(std.testing.allocator, 4, 2);
    defer screen.deinit(std.testing.allocator);
    screen.clear();
    screen.write(0, 0, "AH");
    var buf: [256]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try writeFrame(&w, &screen, .{ .you = 'A', .leader = 'H' });
    try std.testing.expect(std.mem.startsWith(u8, w.buffered(), home));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, w.buffered(), clear_line));
}

test "you and the leader get their colours, everyone else none" {
    var screen: Screen = try .init(std.testing.allocator, 3, 1);
    defer screen.deinit(std.testing.allocator);
    screen.clear();
    screen.write(0, 0, "ABH");
    var buf: [256]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try writeFrame(&w, &screen, .{ .you = 'A', .leader = 'H' });
    try std.testing.expect(std.mem.indexOf(u8, w.buffered(), yellow ++ "A" ++ reset) != null);
    try std.testing.expect(std.mem.indexOf(u8, w.buffered(), bold_green ++ "H" ++ reset) != null);
    try std.testing.expect(std.mem.indexOf(u8, w.buffered(), "B") != null);
    try std.testing.expect(std.mem.indexOf(u8, w.buffered(), yellow ++ "B") == null);
}
// #endregion tests
