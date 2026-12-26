//! How large the terminal's window is.

const std = @import("std");
const builtin = @import("builtin");

// #region size
pub const Size = struct { columns: usize, lines: usize };

/// Null if it isn't a terminal. Ask again before each frame: the window may have changed.
pub fn size(io: std.Io, file: std.Io.File) ?Size {
    if (builtin.os.tag == .windows) {
        var info: windows.Info = undefined;
        if (windows.GetConsoleScreenBufferInfo(file.handle, &info) == 0) return null;
        // The buffer can be longer than the window. Only the window counts.
        return known(info.right - info.left + 1, info.bottom - info.top + 1);
    }
    var answer: std.posix.winsize = .{ .row = 0, .col = 0, .xpixel = 0, .ypixel = 0 };
    const result = io.operate(.{ .device_io_control = .{
        .file = file,
        .code = std.posix.T.IOCGWINSZ,
        .arg = &answer,
    } }) catch return null;
    if (result.device_io_control < 0) return null;
    return known(answer.col, answer.row);
}

fn known(columns: i32, lines: i32) ?Size {
    if (columns <= 0 or lines <= 0) return null;
    return .{ .columns = @intCast(columns), .lines = @intCast(lines) };
}
// #endregion size

/// As in keys.zig: Zig 0.17's standard library has no console functions for Windows.
const windows = struct {
    const Info = extern struct {
        width: i16,
        height: i16,
        cursor_x: i16,
        cursor_y: i16,
        attributes: u16,
        left: i16,
        top: i16,
        right: i16,
        bottom: i16,
        most_width: i16,
        most_height: i16,
    };
    extern "kernel32" fn GetConsoleScreenBufferInfo(console: std.os.windows.HANDLE, info: *Info) callconv(.winapi) c_int;
};

test "a file isn't a window" {
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const file = try tmp.dir.createFile(std.testing.io, "some.txt", .{});
    defer file.close(std.testing.io);
    try std.testing.expectEqual(null, size(std.testing.io, file));
}
