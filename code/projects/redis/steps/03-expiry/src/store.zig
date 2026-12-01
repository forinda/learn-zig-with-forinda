//! The data: every key and its value, in memory, shared by every client; and when keys expire.

const std = @import("std");
const Allocator = std.mem.Allocator;

// #region store
pub const Store = struct {
    gpa: Allocator,
    /// Held for each whole command, so a command is never half done when another starts: INCR can't lose a count.
    mutex: std.Io.Mutex = .init,
    /// Keys and values both owned by the store (copies of what the client sent).
    map: std.StringHashMapUnmanaged([]u8) = .empty,
    /// The keys that expire, and when (milliseconds since 1970). Its keys are the map's: it owns none of them.
    /// An array hash map, so the sweep can pick entries at random by position.
    expires: std.StringArrayHashMapUnmanaged(i64) = .empty,
    // #endregion store

    pub fn deinit(s: *Store) void {
        var entries = s.map.iterator();
        while (entries.next()) |e| {
            s.gpa.free(e.key_ptr.*);
            s.gpa.free(e.value_ptr.*);
        }
        s.map.deinit(s.gpa);
        s.expires.deinit(s.gpa);
    }

    // #region get
    /// The value of `key` at time `now`. A key whose time has passed is deleted here, the moment anyone asks for
    /// it: expired keys are never returned, whether or not the sweep has reached them yet.
    pub fn get(s: *Store, key: []const u8, now: i64) ?[]const u8 {
        if (s.expires.get(key)) |at| if (at <= now) {
            _ = s.remove(key);
            return null;
        };
        return s.map.get(key);
    }
    // #endregion get

    /// Sets `key` to a copy of `value`, replacing any value (and any expiry) it had; `expires_at` null for none.
    pub fn set(s: *Store, key: []const u8, value: []const u8, expires_at: ?i64) !void {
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
        if (expires_at) |at| {
            try s.expires.put(s.gpa, entry.key_ptr.*, at);
        } else _ = s.expires.swapRemove(key);
    }

    /// Changes a value, keeping its expiry (INCR does this: counting doesn't reset a key's time).
    pub fn replace(s: *Store, key: []const u8, value: []const u8) !void {
        try s.set(key, value, s.expires.get(key));
    }

    /// Removes `key`; whether it was there.
    pub fn remove(s: *Store, key: []const u8) bool {
        _ = s.expires.swapRemove(key); // before the key's memory goes: the two maps share it
        const gone = s.map.fetchRemove(key) orelse return false;
        s.gpa.free(gone.key);
        s.gpa.free(gone.value);
        return true;
    }

    /// Gives a live key an expiry time (one already past deletes it now); whether the key was there.
    pub fn expire(s: *Store, key: []const u8, at: i64, now: i64) !bool {
        _ = s.get(key, now) orelse return false;
        if (at <= now) return s.remove(key);
        try s.expires.put(s.gpa, s.map.getKey(key).?, at);
        return true;
    }

    /// Takes a key's expiry away; whether it had one.
    pub fn persist(s: *Store, key: []const u8, now: i64) bool {
        _ = s.get(key, now) orelse return false;
        return s.expires.swapRemove(key);
    }

    /// Milliseconds until `key` expires: -1 if it never does, -2 if there's no such key (Redis's answers).
    pub fn ttl(s: *Store, key: []const u8, now: i64) i64 {
        _ = s.get(key, now) orelse return -2;
        const at = s.expires.get(key) orelse return -1;
        return at - now;
    }

    // #region sweep
    /// Deletes expired keys nobody is asking for, Redis's way: look at 20 keys that have an expiry, chosen at random,
    /// delete the expired ones, and go again while more than a quarter of them were. Most of the time that's one
    /// look; when many keys have expired at once, it keeps going. Returns how many it deleted.
    pub fn sweep(s: *Store, now: i64, random: std.Random) usize {
        var deleted: usize = 0;
        for (0..16) |_| { // at most 16 rounds per call: one call never holds the lock for long
            var expired: usize = 0;
            const sample = @min(20, s.expires.count());
            for (0..sample) |_| {
                if (s.expires.count() == 0) break;
                const i = random.uintLessThan(usize, s.expires.count());
                if (s.expires.values()[i] <= now) {
                    _ = s.remove(s.expires.keys()[i]);
                    expired += 1;
                }
            }
            deleted += expired;
            if (expired * 4 <= sample) break;
        }
        return deleted;
    }
    // #endregion sweep
};

test "an expired key is gone for every way of asking, before any sweep" {
    var s: Store = .{ .gpa = std.testing.allocator };
    defer s.deinit();
    try s.set("k", "v", 1000);
    try std.testing.expectEqualStrings("v", s.get("k", 999).?);
    try std.testing.expectEqual(@as(i64, 1), s.ttl("k", 999));
    try std.testing.expectEqual(@as(?[]const u8, null), s.get("k", 1000));
    try std.testing.expectEqual(@as(i64, -2), s.ttl("k", 1000));
    try std.testing.expectEqual(@as(u32, 0), s.map.count()); // and its memory is freed
    try s.set("k", "v", 1000);
    try std.testing.expect(!try s.expire("k", 5000, 2000)); // gone by then: nothing to expire
    try std.testing.expect(!s.persist("k", 2000));
}

test "SET clears an expiry, replace keeps it, persist takes it away" {
    var s: Store = .{ .gpa = std.testing.allocator };
    defer s.deinit();
    try s.set("q", "5", 100_000);
    try s.replace("q", "6");
    try std.testing.expectEqual(@as(i64, 100_000), s.ttl("q", 0));
    try s.set("q", "7", null);
    try std.testing.expectEqual(@as(i64, -1), s.ttl("q", 0));
    try std.testing.expect(try s.expire("q", 50, 0));
    try std.testing.expect(s.persist("q", 0));
    try std.testing.expect(!s.persist("q", 0));
    try std.testing.expect(try s.expire("q", -1, 0)); // a time already past: deleted now
    try std.testing.expectEqual(@as(?[]const u8, null), s.get("q", 0));
}

// #region test-sweep
test "the sweep frees expired keys nobody asks for, and leaves the rest" {
    var s: Store = .{ .gpa = std.testing.allocator };
    defer s.deinit();
    var prng: std.Random.DefaultPrng = .init(1);
    var name: [16]u8 = undefined;
    for (0..1000) |i| try s.set(try std.fmt.bufPrint(&name, "gone{d}", .{i}), "x", 10); // all expired by time 10
    for (0..100) |i| try s.set(try std.fmt.bufPrint(&name, "later{d}", .{i}), "x", 1_000_000);
    for (0..100) |i| try s.set(try std.fmt.bufPrint(&name, "kept{d}", .{i}), "x", null);
    for (0..1000) |_| _ = s.sweep(20, prng.random()); // the sweep runs ten times a second, for ever
    try std.testing.expectEqual(@as(u32, 200), s.map.count());
    try std.testing.expectEqual(@as(usize, 100), s.expires.count());
}
// #endregion test-sweep
