//! kv as a library: what another program imports. A log on disk with an index in memory; changes are appended,
//! checked when the log is opened, and compacted on request.
//!
//!     var db: kv.Db = try .open(io, gpa, dir, "data.kv", .{});
//!     defer db.close();
//!     try db.put("colour", "blue");
//!     const value = try db.get(gpa, "colour"); // yours to free

// #region api
pub const Db = @import("db.zig").Db;
pub const Options = @import("db.zig").Options;
/// One change for `Db.putMany`: a key, and its new value (null deletes it).
pub const Change = @import("log.zig").Record;
// #endregion api

test {
    _ = @import("db.zig");
    _ = @import("log.zig");
}
