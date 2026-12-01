//! The game's rules, with no terminal in sight: courses, riders, races, seasons, and the files they're kept in.
//! A module of its own, so more than one program can use it (the game, and the stats tool).

pub const course = @import("course.zig");
pub const race = @import("race.zig");
pub const field = @import("field.zig");
pub const map = @import("map.zig");
pub const pace = @import("pace.zig");
pub const db = @import("db.zig");
pub const results = @import("results.zig");
pub const season = @import("season.zig");
pub const text = @import("text.zig");
pub const sim = @import("sim.zig");
pub const course_files = @import("course_files.zig");
pub const course_format = @import("course_format.zig");
pub const save = @import("save.zig");
pub const best = @import("best.zig");

test {
    _ = course;
    _ = race;
    _ = field;
    _ = map;
    _ = pace;
    _ = db;
    _ = results;
    _ = season;
    _ = text;
    _ = sim;
    _ = course_files;
    _ = course_format;
    _ = save;
    _ = best;
}
/// The script language for computer riders' tactics (packages/ride), for the programs that load scripts.
pub const ride = @import("ride");
