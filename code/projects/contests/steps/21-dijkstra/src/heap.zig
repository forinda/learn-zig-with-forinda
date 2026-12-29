//! A binary heap of (distance, node) pairs, as an array.
//!
//! The heap property is local: every entry is no larger than its two children, at `2i + 1` and `2i + 2`. Nothing
//! is sorted - the array is not in order and never becomes so - but the smallest entry is always at the front,
//! and restoring the property after a push or a pop costs one walk up or down, which is `log n` swaps.

const std = @import("std");

pub const Entry = struct { distance: u64, node: u32 };

pub const Heap = struct {
    items: []Entry,
    len: usize,

    pub fn init(items: []Entry) Heap {
        return .{ .items = items, .len = 0 };
    }

    // #region push
    /// Put it at the end, then walk it up past every parent it is smaller than.
    pub fn push(self: *Heap, entry: Entry) void {
        std.debug.assert(self.len < self.items.len);
        var i = self.len;
        self.items[i] = entry;
        self.len += 1;
        while (i > 0) {
            const parent = (i - 1) / 2;
            if (self.items[parent].distance <= self.items[i].distance) break;
            std.mem.swap(Entry, &self.items[parent], &self.items[i]);
            i = parent;
        }
    }
    // #endregion push

    // #region pop
    /// Take the front, move the last entry there, and walk it down past whichever child is smaller.
    ///
    /// Down, not up, and past the *smaller* child: swapping with the larger one would put a bigger value above a
    /// smaller one and break the property it is meant to restore.
    pub fn pop(self: *Heap) Entry {
        std.debug.assert(self.len > 0);
        const smallest = self.items[0];
        self.len -= 1;
        self.items[0] = self.items[self.len];

        var i: usize = 0;
        while (true) {
            const left = i * 2 + 1;
            const right = left + 1;
            var next = i;
            if (left < self.len and self.items[left].distance < self.items[next].distance) next = left;
            if (right < self.len and self.items[right].distance < self.items[next].distance) next = right;
            if (next == i) break;
            std.mem.swap(Entry, &self.items[i], &self.items[next]);
            i = next;
        }
        return smallest;
    }
    // #endregion pop
};

const testing = std.testing;

test "the smallest comes out first, whatever order they go in" {
    var items: [8]Entry = undefined;
    var h = Heap.init(&items);
    for ([_]u64{ 5, 1, 4, 1, 9, 2, 6 }, 0..) |d, i| h.push(.{ .distance = d, .node = @intCast(i) });

    var last: u64 = 0;
    var out: [7]u64 = undefined;
    for (&out) |*o| {
        const e = h.pop();
        try testing.expect(e.distance >= last);
        last = e.distance;
        o.* = e.distance;
    }
    try testing.expectEqualSlices(u64, &[_]u64{ 1, 1, 2, 4, 5, 6, 9 }, &out);
    try testing.expectEqual(@as(usize, 0), h.len);
}

test "pushes and pops interleaved leave the rest in order" {
    var items: [64]Entry = undefined;
    var h = Heap.init(&items);
    var rng = std.Random.DefaultPrng.init(31);
    const r = rng.random();

    for (0..2000) |_| {
        h.len = 0;
        var live: usize = 0;
        for (0..60) |_| {
            if (live == 0 or (live < 30 and r.boolean())) {
                h.push(.{ .distance = r.uintLessThan(u64, 1000), .node = 0 });
                live += 1;
            } else {
                _ = h.pop();
                live -= 1;
            }
        }
        var prev: u64 = 0;
        while (h.len > 0) {
            const e = h.pop();
            try testing.expect(e.distance >= prev);
            prev = e.distance;
        }
    }
}

test "the array is not sorted, only the front is right" {
    var items: [8]Entry = undefined;
    var h = Heap.init(&items);
    for ([_]u64{ 3, 1, 2 }) |d| h.push(.{ .distance = d, .node = 0 });
    try testing.expectEqual(@as(u64, 1), h.items[0].distance);
    // 3 sits after 2 in the array, which is the inversion a sorted array cannot have. Checking only that one of
    // the two holds 3 would pass on [1, 2, 3] as well, and so would let a push that sorted the array through.
    try testing.expect(h.items[1].distance > h.items[2].distance);
}
