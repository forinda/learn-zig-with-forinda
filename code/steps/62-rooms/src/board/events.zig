//! The board's Socket.IO events: each public function is an event a client can emit, by its name. What a function
//! returns answers the client's acknowledgement.
//!
//!     socket.emitWithAck("top", "Compile Pass")   ->   [{"rider":"Heap","time_s":1270}, ...]

const std = @import("std");
const results = @import("sim").results;
const Socket = @import("sio/socket.zig").Socket;
const Shared = @import("main.zig").Shared;
const races = @import("races.zig");

// #region events
pub const Events = struct {
    /// Wins per rider, most first.
    pub fn wins(socket: *Socket) ![]const results.Wins {
        const shared = app(socket);
        try shared.mutex.lock(socket.conn.io);
        defer shared.mutex.unlock(socket.conn.io);
        return results.winsPerRider(shared.db, socket.arena);
    }

    /// Watch the race from `seed`: join its room, `race:<seed>`, and get its `tick` and `finish` events. The first
    /// viewer starts the race; later ones join it where it is.
    pub fn watch(socket: *Socket, seed: u64) !Watching {
        const shared = app(socket);
        const room = try std.fmt.allocPrint(socket.arena, "race:{d}", .{seed});
        if (try shared.hub.join(socket, room)) |id| { // this viewer made the room: start its race
            const io = socket.conn.io;
            const name = try shared.hub.gpa.dupe(u8, room); // the race's own copy: the arena goes when we return
            shared.races_lock.lockUncancelable(io);
            defer shared.races_lock.unlock(io);
            shared.races.concurrent(io, races.run, .{ shared, name, id, seed }) catch |e| {
                shared.hub.gpa.free(name);
                return e;
            };
        }
        return .{ .room = room, .seed = seed };
    }

    /// The five fastest wins on `course`.
    pub fn top(socket: *Socket, course: []const u8) ![]const results.Time {
        const shared = app(socket);
        try shared.mutex.lock(socket.conn.io);
        defer shared.mutex.unlock(socket.conn.io);
        return results.fastest(shared.db, socket.arena, course, 5);
    }
};
// #endregion events

pub const Watching = struct { room: []const u8, seed: u64 };

/// The board's state, which every socket carries (not an event: not in Events).
fn app(socket: *Socket) *Shared {
    return @ptrCast(@alignCast(socket.app.?));
}
