//! What an IPv4 address and prefix mean: `zig build netinfo -- 192.168.1.37/24`.

const std = @import("std");
const ip = @import("net");

// #region main
pub fn main(init: std.process.Init) !void {
    var buf: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buf);
    const out = &stdout.interface;
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len != 2) {
        try out.writeAll("usage: netinfo <address>[/prefix], for example 192.168.1.37/24\n");
        return out.flush();
    }
    const net = ip.Subnet.parse(args[1]) catch |e| {
        try out.print("not an IPv4 address and prefix ({s}): {s}\n", .{ @errorName(e), args[1] });
        return out.flush();
    };
    try report(out, net);
    try out.flush();
}

/// Everything an address and prefix say.
fn report(w: *std.Io.Writer, net: ip.Subnet) !void {
    try w.print("address    {f} ({s})\n", .{ ip.dotted(net.address), ip.kind(net.address) });
    try w.print("mask       {f} (/{d})\n", .{ ip.dotted(net.mask()), net.prefix });
    try w.print("network    {f}\n", .{ip.dotted(net.network())});
    try w.print("broadcast  {f}\n", .{ip.dotted(net.broadcast())});
    try w.print("hosts      {f} - {f} ({d})\n", .{ ip.dotted(net.firstHost()), ip.dotted(net.lastHost()), net.hostCount() });
}
// #endregion main

// #region tests
test "the report for a home network address" {
    var buf: [512]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    try report(&w, try ip.Subnet.parse("192.168.1.37/24"));
    try std.testing.expectEqualStrings(
        \\address    192.168.1.37 (private (192.168.0.0/16))
        \\mask       255.255.255.0 (/24)
        \\network    192.168.1.0
        \\broadcast  192.168.1.255
        \\hosts      192.168.1.1 - 192.168.1.254 (254)
        \\
    , w.buffered());
}
// #endregion tests
