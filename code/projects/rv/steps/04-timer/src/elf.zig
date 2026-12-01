//! ELF, the file format compilers write programs in: a header, then "program headers" saying which bytes of the
//! file go where in memory. Loading a program is copying those bytes there, then starting at the entry address.

const std = @import("std");
const Bus = @import("bus.zig").Bus;

// #region load
/// Copies each loadable segment of a 32-bit little-endian RISC-V ELF file into the machine's memory (zeroing the
/// part the file doesn't have: zeroed variables), and returns the address to start at.
pub fn load(bus: *Bus, file: []const u8) !u32 {
    if (file.len < 52 or !std.mem.eql(u8, file[0..4], "\x7fELF")) return error.NotElf;
    if (file[4] != 1 or file[5] != 1) return error.Not32BitLittleEndian; // ELFCLASS32, ELFDATA2LSB
    if (read(u16, file, 18) != 243) return error.NotRiscV; // e_machine: EM_RISCV
    const entry = read(u32, file, 24);
    const ph_offset = read(u32, file, 28);
    const ph_size = read(u16, file, 42);
    const ph_count = read(u16, file, 44);
    for (0..ph_count) |n| {
        const ph = ph_offset + n * ph_size;
        if (ph + 32 > file.len) return error.BadElf;
        if (read(u32, file, ph) != 1) continue; // only PT_LOAD segments go into memory
        const offset = read(u32, file, ph + 4);
        const vaddr = read(u32, file, ph + 8);
        const file_size = read(u32, file, ph + 16);
        const mem_size = read(u32, file, ph + 20);
        if (@as(u64, offset) + file_size > file.len or file_size > mem_size) return error.BadElf;
        for (0..mem_size) |i| { // byte by byte through the bus: a segment outside RAM is an error, not a crash
            const byte: u8 = if (i < file_size) file[offset + i] else 0;
            try bus.store(u8, vaddr + @as(u32, @intCast(i)), byte);
        }
    }
    return entry;
}
// #endregion load

fn read(comptime T: type, file: []const u8, at: usize) T {
    return std.mem.readInt(T, file[at..][0..@sizeOf(T)], .little);
}
