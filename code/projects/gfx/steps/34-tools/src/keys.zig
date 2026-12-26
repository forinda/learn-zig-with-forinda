//! Keys as they're pressed: the terminal in raw mode, and turning its bytes into keys.

const std = @import("std");
const builtin = @import("builtin");

// #region decode
/// A key the editor understands.
pub const Key = union(enum) { char: u8, up, down, left, right, escape };

/// Turns the bytes a terminal sends into keys. Most keys are one byte; arrows are three (ESC, `[`, a letter), and
/// those can arrive split across two reads, so the decoder remembers where it got to.
pub const KeyDecoder = struct {
    state: enum { plain, after_escape, in_sequence } = .plain,

    /// Decodes `bytes` into `keys` (as many as fit) and returns the keys found.
    pub fn feed(self: *KeyDecoder, bytes: []const u8, keys: []Key) []Key {
        var n: usize = 0;
        for (bytes) |byte| {
            if (n == keys.len) break;
            switch (self.state) {
                .plain => if (byte == 0x1b) {
                    self.state = .after_escape;
                } else {
                    keys[n] = .{ .char = byte };
                    n += 1;
                },
                .after_escape => if (byte == '[') {
                    self.state = .in_sequence;
                } else { // ESC then something else: the escape key, then this byte as itself
                    keys[n] = .escape;
                    n += 1;
                    self.state = .plain;
                    if (n < keys.len) n += self.feed(&.{byte}, keys[n..]).len;
                },
                .in_sequence => {
                    if (byte >= 0x30 and byte <= 0x3f) continue; // numbers and `;` inside a sequence: skip
                    self.state = .plain; // any other byte ends the sequence
                    const key: ?Key = switch (byte) {
                        'A' => .up,
                        'B' => .down,
                        'C' => .right,
                        'D' => .left,
                        else => null, // a sequence the editor doesn't use
                    };
                    if (key) |k| {
                        keys[n] = k;
                        n += 1;
                    }
                },
            }
        }
        return keys[0..n];
    }

    /// No more bytes are coming for now: an ESC on its own was the escape key.
    pub fn flush(self: *KeyDecoder, keys: []Key) []Key {
        defer self.state = .plain;
        if (self.state != .after_escape or keys.len == 0) return keys[0..0];
        keys[0] = .escape;
        return keys[0..1];
    }
};

// #endregion decode

// #region raw
/// The terminal in raw mode: each key as it's pressed (not a line at a time, after Enter), and not echoed.
/// `leave` puts it back as it was; call it on every way out, or the terminal stays raw after the program ends.
pub const RawMode = struct {
    original: if (builtin.os.tag == .windows) u32 else std.posix.termios,

    pub fn enter(stdin: std.Io.File) !RawMode {
        if (builtin.os.tag == .windows) {
            var mode: u32 = undefined;
            if (windows.GetConsoleMode(stdin.handle, &mode) == 0) return error.NotATerminal;
            const raw = (mode & ~windows.cooked_input) | windows.virtual_terminal_input;
            if (windows.SetConsoleMode(stdin.handle, raw) == 0) return error.NotATerminal;
            return .{ .original = mode };
        }
        const original = try std.posix.tcgetattr(stdin.handle);
        var raw = original;
        raw.lflag.ICANON = false; // keys one at a time, not a line at a time
        raw.lflag.ECHO = false; // and not printed
        raw.lflag.ISIG = false; // Ctrl+C is a key like any other, so that nothing ends without `leave`
        raw.cc[@backingInt(std.posix.V.MIN)] = 0; // a read returns at once, with or without a key
        raw.cc[@backingInt(std.posix.V.TIME)] = 0;
        try std.posix.tcsetattr(stdin.handle, .NOW, raw);
        return .{ .original = original };
    }

    pub fn leave(self: RawMode, stdin: std.Io.File) void {
        if (builtin.os.tag == .windows) {
            _ = windows.SetConsoleMode(stdin.handle, self.original);
        } else {
            std.posix.tcsetattr(stdin.handle, .NOW, self.original) catch {};
        }
    }
};

/// Whatever bytes are waiting, without waiting for more: an empty slice when no key has been pressed.
pub fn readAvailable(stdin: std.Io.File, buf: []u8) ![]u8 {
    if (builtin.os.tag == .windows) {
        if (windows.WaitForSingleObject(stdin.handle, 0) != 0) return buf[0..0]; // nothing waiting
        var n: u32 = 0;
        if (windows.ReadFile(stdin.handle, buf.ptr, @intCast(buf.len), &n, null) == 0) return error.ReadFailed;
        return buf[0..n];
    }
    const n = try std.posix.read(stdin.handle, buf);
    return buf[0..n];
}

/// The keys pressed since the last call, decoded into `keys`, without waiting for more.
pub fn readKeys(stdin: std.Io.File, decoder: *KeyDecoder, keys: []Key) ![]Key {
    var bytes: [16]u8 = undefined;
    return decoder.feed(try readAvailable(stdin, &bytes), keys);
}

// #endregion raw

/// Zig 0.17's standard library has no console functions for Windows, so these are declared here: they live in
/// kernel32.dll, which every Windows program can call.
const windows = struct {
    const HANDLE = std.os.windows.HANDLE;
    const cooked_input: u32 = 0x1 | 0x2 | 0x4; // processed (Ctrl+C), line and echo input
    const virtual_terminal_input: u32 = 0x200; // arrows arrive as escape sequences, as on other systems
    extern "kernel32" fn GetConsoleMode(console: HANDLE, mode: *u32) callconv(.winapi) c_int;
    extern "kernel32" fn SetConsoleMode(console: HANDLE, mode: u32) callconv(.winapi) c_int;
    extern "kernel32" fn WaitForSingleObject(handle: HANDLE, milliseconds: u32) callconv(.winapi) u32;
    extern "kernel32" fn ReadFile(file: HANDLE, buf: [*]u8, len: u32, read: *u32, overlapped: ?*anyopaque) callconv(.winapi) c_int;
};

// #region test
test "plain keys come out as they are" {
    var decoder: KeyDecoder = .{};
    var keys: [8]Key = undefined;
    const got = decoder.feed("q ", &keys);
    try std.testing.expectEqual(@as(usize, 2), got.len);
    try std.testing.expectEqual(Key{ .char = 'q' }, got[0]);
    try std.testing.expectEqual(Key{ .char = ' ' }, got[1]);
}

test "arrows are escape sequences, even split across two reads" {
    var decoder: KeyDecoder = .{};
    var keys: [8]Key = undefined;
    try std.testing.expectEqual(@as(usize, 0), decoder.feed("\x1b[", &keys).len); // not a key yet
    const got = decoder.feed("Aw\x1b[B", &keys);
    try std.testing.expectEqualSlices(Key, &.{ .up, .{ .char = 'w' }, .down }, got);
}

test "an unknown escape sequence is skipped, not read as letters" {
    var decoder: KeyDecoder = .{};
    var keys: [8]Key = undefined;
    const got = decoder.feed("\x1b[Zq", &keys); // shift-tab, then q
    try std.testing.expectEqualSlices(Key, &.{.{ .char = 'q' }}, got);
}

test "escape on its own is the escape key" {
    var decoder: KeyDecoder = .{};
    var keys: [8]Key = undefined;
    _ = decoder.feed("\x1b", &keys); // could be the start of a sequence: wait
    const got = decoder.flush(&keys); // nothing followed: it was the escape key
    try std.testing.expectEqualSlices(Key, &.{.escape}, got);
}
// #endregion test
