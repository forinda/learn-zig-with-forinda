//! The flat graph of step 19, with a weight on each edge.

const std = @import("std");

pub const Edge = struct { from: u32, to: u32, weight: u32 };

/// Node `v`'s edges are `targets[starts[v]..starts[v + 1]]`, paired with `weights` at the same indices.
pub const Graph = struct {
    starts: []u32,
    targets: []u32,
    weights: []u32,

    pub fn count(self: Graph) usize {
        return self.starts.len - 1;
    }

    pub fn edgesFrom(self: Graph, v: u32) struct { to: []const u32, w: []const u32 } {
        return .{ .to = self.targets[self.starts[v]..self.starts[v + 1]], .w = self.weights[self.starts[v]..self.starts[v + 1]] };
    }

    pub fn build(starts: []u32, targets: []u32, weights: []u32, edges: []const Edge) Graph {
        const n = starts.len - 1;
        @memset(starts, 0);
        for (edges) |e| {
            std.debug.assert(e.from < n and e.to < n);
            starts[e.from + 1] += 1;
        }
        for (1..n + 1) |v| starts[v] += starts[v - 1];
        const at: []u32 = starts[0..n];
        for (edges) |e| {
            targets[at[e.from]] = e.to;
            weights[at[e.from]] = e.weight;
            at[e.from] += 1;
        }
        var v: usize = n;
        while (v > 0) : (v -= 1) starts[v] = starts[v - 1];
        starts[0] = 0;
        return .{ .starts = starts, .targets = targets[0..edges.len], .weights = weights[0..edges.len] };
    }
};

pub const far: u32 = std.math.maxInt(u32);
