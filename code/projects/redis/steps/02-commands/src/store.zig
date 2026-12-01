//! The data: every key and its value, in memory, shared by every client.

const std = @import("std");
const Allocator = std.mem.Allocator;

// #region store
pub const Store = struct {
    gpa: Allocator,
    /// Held for each whole command, so a command is never half done when another starts: INCR can't lose a count.
    mutex: std.Io.Mutex = .init,
    /// Keys and values both owned by the store (copies of what the client sent).
    map: std.StringHashMapUnmanaged([]u8) = .empty,
    // #endregion store

    pub fn deinit(s: *Store) void {
        var entries = s.map.iterator();
        while (entries.next()) |e| {
            s.gpa.free(e.key_ptr.*);
            s.gpa.free(e.value_ptr.*);
        }
        s.map.deinit(s.gpa);
    }

    pub fn get(s: *const Store, key: []const u8) ?[]const u8 {
        return s.map.get(key);
    }

    // #region set
    /// Sets `key` to a copy of `value`, replacing (and freeing) any value it had.
    pub fn set(s: *Store, key: []const u8, value: []const u8) !void {
        const copy = try s.gpa.dupe(u8, value);
        errdefer s.gpa.free(copy);
        const entry = try s.map.getOrPut(s.gpa, key);
        if (entry.found_existing) {
            s.gpa.free(entry.value_ptr.*);
        } else {
            entry.key_ptr.* = s.gpa.dupe(u8, key) catch |e| {
                s.map.removeByPtr(entry.key_ptr);
                return e;
            };
        }
        entry.value_ptr.* = copy;
    }
    // #endregion set

    /// Removes `key`; whether it was there.
    pub fn remove(s: *Store, key: []const u8) bool {
        const gone = s.map.fetchRemove(key) orelse return false;
        s.gpa.free(gone.key);
        s.gpa.free(gone.value);
        return true;
    }
};

test "set copies, replaces and frees; remove frees" {
    var s: Store = .{ .gpa = std.testing.allocator };
    defer s.deinit();
    var value = "blue".*;
    try s.set("colour", &value);
    value[0] = 'g'; // the store has its own copy
    try std.testing.expectEqualStrings("blue", s.get("colour").?);
    try s.set("colour", "green");
    try std.testing.expectEqualStrings("green", s.get("colour").?);
    try std.testing.expect(s.remove("colour"));
    try std.testing.expect(!s.remove("colour"));
}
