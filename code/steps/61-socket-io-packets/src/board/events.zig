//! The board's Socket.IO events: each public function is an event a client can emit, by its name. What a function
//! returns answers the client's acknowledgement.
//!
//!     socket.emitWithAck("top", "Compile Pass")   ->   [{"rider":"Heap","time_s":1270}, ...]

const std = @import("std");
const results = @import("sim").results;
const Socket = @import("sio/socket.zig").Socket;
const Shared = @import("main.zig").Shared;

// #region events
pub const Events = struct {
    /// Wins per rider, most first.
    pub fn wins(socket: *Socket) ![]const results.Wins {
        const shared = app(socket);
        try shared.mutex.lock(socket.conn.io);
        defer shared.mutex.unlock(socket.conn.io);
        return results.winsPerRider(shared.db, socket.arena);
    }

    /// The five fastest wins on `course`.
    pub fn top(socket: *Socket, course: []const u8) ![]const results.Time {
        const shared = app(socket);
        try shared.mutex.lock(socket.conn.io);
        defer shared.mutex.unlock(socket.conn.io);
        return results.fastest(shared.db, socket.arena, course, 5);
    }
};

/// The board's state, which every socket carries (not an event: not in Events).
fn app(socket: *Socket) *Shared {
    return @ptrCast(@alignCast(socket.app.?));
}
// #endregion events
