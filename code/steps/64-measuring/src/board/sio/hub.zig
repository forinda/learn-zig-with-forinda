//! Rooms: named groups of sockets, so one event can go to everyone in a room. A socket can be in many rooms.

const std = @import("std");
const engine = @import("engine.zig");
const Socket = @import("socket.zig").Socket;

pub const Hub = struct {
    gpa: std.mem.Allocator,
    io: std.Io,
    /// One lock for every room. It's held while an event goes out to a room, so a socket can't leave (and its memory
    /// go) in the middle of being sent to.
    lock: std.Io.Mutex = .init,
    rooms: std.StringHashMapUnmanaged(Room) = .empty,
    next_id: u64 = 1,

    pub const Room = struct {
        id: u64, // a room made again under the same name is a different room
        members: std.ArrayList(*Socket) = .empty,
    };

    pub fn init(gpa: std.mem.Allocator, io: std.Io) Hub {
        return .{ .gpa = gpa, .io = io };
    }

    pub fn deinit(hub: *Hub) void {
        var it = hub.rooms.iterator();
        while (it.next()) |entry| {
            hub.gpa.free(entry.key_ptr.*);
            entry.value_ptr.members.deinit(hub.gpa);
        }
        hub.rooms.deinit(hub.gpa);
    }

    /// Puts `socket` in the room `name` (made if it isn't there). Returns the room's id if this made it.
    pub fn join(hub: *Hub, socket: *Socket, name: []const u8) !?u64 {
        hub.lock.lockUncancelable(hub.io);
        defer hub.lock.unlock(hub.io);
        const entry = try hub.rooms.getOrPut(hub.gpa, name);
        const made = !entry.found_existing;
        if (made) {
            entry.key_ptr.* = hub.gpa.dupe(u8, name) catch |e| {
                hub.rooms.removeByPtr(entry.key_ptr);
                return e;
            };
            entry.value_ptr.* = .{ .id = hub.next_id };
            hub.next_id += 1;
        }
        const room = entry.value_ptr;
        for (room.members.items) |member| if (member == socket) return null; // already in
        try room.members.append(hub.gpa, socket);
        return if (made) room.id else null;
    }

    /// Takes `socket` out of every room it's in (it's disconnecting). Rooms left empty are removed.
    pub fn leaveAll(hub: *Hub, socket: *Socket) void {
        hub.lock.lockUncancelable(hub.io); // even when cancelled: the socket must be out before its memory goes
        defer hub.lock.unlock(hub.io);
        var it = hub.rooms.iterator();
        while (it.next()) |entry| {
            const members = &entry.value_ptr.members;
            for (members.items, 0..) |member, i| if (member == socket) {
                _ = members.swapRemove(i);
                break;
            };
        }
        // Then the empty rooms, one at a time: removing from a map while iterating over it isn't allowed.
        while (true) {
            var rooms = hub.rooms.iterator();
            const empty = while (rooms.next()) |entry| {
                if (entry.value_ptr.members.items.len == 0) break entry.key_ptr.*;
            } else break;
            hub.remove(empty);
        }
    }

    /// Removes a room (the lock is held).
    fn remove(hub: *Hub, name: []const u8) void {
        const entry = hub.rooms.fetchRemove(name) orelse return;
        var room = entry.value;
        room.members.deinit(hub.gpa);
        hub.gpa.free(entry.key);
    }

    /// Takes `socket` out of the room `name` (removed if that leaves it empty).
    pub fn leave(hub: *Hub, socket: *Socket, name: []const u8) void {
        hub.lock.lockUncancelable(hub.io);
        defer hub.lock.unlock(hub.io);
        const room = hub.rooms.getPtr(name) orelse return;
        for (room.members.items, 0..) |member, i| if (member == socket) {
            _ = room.members.swapRemove(i);
            break;
        };
        if (room.members.items.len == 0) hub.remove(name);
    }

    /// Removes the room `name`, if it's still the room with `id` (a race closing the room it ran in).
    pub fn close(hub: *Hub, name: []const u8, id: u64) void {
        hub.lock.lockUncancelable(hub.io);
        defer hub.lock.unlock(hub.io);
        const room = hub.rooms.getPtr(name) orelse return;
        if (room.id == id) hub.remove(name);
    }

    pub fn roomCount(hub: *Hub) usize {
        hub.lock.lockUncancelable(hub.io);
        defer hub.lock.unlock(hub.io);
        return hub.rooms.count();
    }

    /// The room `name`, for `.emit(...)`: `hub.to("race:7").emit("tick", .{tick})`.
    pub fn to(hub: *Hub, name: []const u8) Broadcast {
        return .{ .hub = hub, .name = name, .id = null };
    }

    /// The same, but only while the room is still the one with this id (see `Broadcast.emit`).
    pub fn toRoom(hub: *Hub, name: []const u8, id: u64) Broadcast {
        return .{ .hub = hub, .name = name, .id = id };
    }
};

pub const Broadcast = struct {
    hub: *Hub,
    name: []const u8,
    id: ?u64,

    /// Sends an event to everyone in the room: the text is made once, then sent to each. Returns false if there's no
    /// such room (or it's no longer the room with `id`): nobody to send to.
    pub fn emit(b: Broadcast, event: []const u8, args: anytype) !bool {
        const text = try Socket.eventText(b.hub.gpa, event, args);
        defer b.hub.gpa.free(text);
        b.hub.lock.lockUncancelable(b.hub.io);
        defer b.hub.lock.unlock(b.hub.io);
        const room = b.hub.rooms.getPtr(b.name) orelse return false;
        if (b.id) |id| if (room.id != id) return false;
        for (room.members.items) |member| member.conn.send(.message, text) catch {}; // a broken one ends on its own
        return true;
    }
};

/// A socket whose frames go into a buffer (as in socket.zig's tests).
const Capture = struct {
    buf: [2048]u8 = undefined,
    w: std.Io.Writer = undefined,
    conn: engine.Conn = undefined,
    socket: Socket = undefined,

    fn init(c: *Capture) void {
        c.w = .fixed(&c.buf);
        c.conn = .{ .io = std.testing.io, .out = &c.w, .sid = @splat('s') };
        c.socket = .{ .conn = &c.conn, .gpa = std.testing.allocator, .sid = @splat('x') };
    }
    fn count(c: *Capture, text: []const u8) usize {
        return std.mem.count(u8, c.w.buffered(), text);
    }
};

test "an event to a room reaches everyone in it, and only them" {
    var hub: Hub = .init(std.testing.allocator, std.testing.io);
    defer hub.deinit();
    var a: Capture = .{};
    var b: Capture = .{};
    var c: Capture = .{};
    inline for (.{ &a, &b, &c }) |x| x.init();
    _ = try hub.join(&a.socket, "race:7");
    _ = try hub.join(&b.socket, "race:7");
    _ = try hub.join(&c.socket, "race:8");
    _ = try hub.to("race:7").emit("tick", .{.{ .clock = 1 }});
    try std.testing.expectEqual(@as(usize, 1), a.count("42[\"tick\",{\"clock\":1}]"));
    try std.testing.expectEqual(@as(usize, 1), b.count("42[\"tick\",{\"clock\":1}]"));
    try std.testing.expectEqual(@as(usize, 0), c.count("tick"));
}

test "leaving: no more events, and an empty room is gone" {
    var hub: Hub = .init(std.testing.allocator, std.testing.io);
    defer hub.deinit();
    var a: Capture = .{};
    var b: Capture = .{};
    a.init();
    b.init();
    _ = try hub.join(&a.socket, "race:7");
    _ = try hub.join(&b.socket, "race:7");
    hub.leaveAll(&a.socket); // a disconnects
    _ = try hub.to("race:7").emit("tick", .{2});
    try std.testing.expectEqual(@as(usize, 0), a.count("tick"));
    try std.testing.expectEqual(@as(usize, 1), b.count("tick"));
    try std.testing.expectEqual(@as(usize, 1), hub.roomCount());
    hub.leaveAll(&b.socket);
    try std.testing.expectEqual(@as(usize, 0), hub.roomCount());
}

test "joining twice is joining once" {
    var hub: Hub = .init(std.testing.allocator, std.testing.io);
    defer hub.deinit();
    var a: Capture = .{};
    a.init();
    _ = try hub.join(&a.socket, "race:7");
    _ = try hub.join(&a.socket, "race:7");
    _ = try hub.to("race:7").emit("tick", .{3});
    try std.testing.expectEqual(@as(usize, 1), a.count("tick"));
}
