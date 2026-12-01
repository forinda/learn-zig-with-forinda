//! What a script works with: the race's inputs, and the values expressions have.

const std = @import("std");

// #region values
/// The same as Tour's: what's under a rider's wheels, and what it has decided to do.
pub const Terrain = enum { flat, climb, descent };
pub const Plan = enum { steady, attack, recover };

/// A value while the script runs. The checker has made sure each expression is always the same kind.
pub const Value = union(enum) {
    number: f64,
    boolean: bool,
    terrain: Terrain,
    plan: Plan,
};

/// A value's kind, as the checker reasons about it before anything runs.
pub const Type = std.meta.Tag(Value);

/// What the race tells a script each second. Scripts can read these, not change them.
pub const Inputs = struct {
    energy: f64 = 100, // 0 to 100
    to_go: f64 = 5000, // metres to the line
    terrain: Terrain = .flat,
    keen: bool = false,
    plan: Plan = .steady, // what the rider is doing now
};
// #endregion values

/// The names a script can read without assigning them: the inputs, and the terrain and plan names.
pub fn builtin(name: []const u8, inputs: Inputs) ?Value {
    if (std.mem.eql(u8, name, "energy")) return .{ .number = inputs.energy };
    if (std.mem.eql(u8, name, "to_go")) return .{ .number = inputs.to_go };
    if (std.mem.eql(u8, name, "terrain")) return .{ .terrain = inputs.terrain };
    if (std.mem.eql(u8, name, "keen")) return .{ .boolean = inputs.keen };
    if (std.mem.eql(u8, name, "plan")) return .{ .plan = inputs.plan };
    if (std.meta.stringToEnum(Terrain, name)) |t| return .{ .terrain = t };
    if (std.meta.stringToEnum(Plan, name)) |p| return .{ .plan = p };
    return null;
}

/// How a type is named in an error.
pub fn typeName(t: Type) []const u8 {
    return switch (t) {
        .number => "a number",
        .boolean => "True or False",
        .terrain => "a terrain",
        .plan => "a plan",
    };
}
