//! The bus: every load and store goes here, and the address decides where it lands. RAM is one range; a device is
//! another, and reading or writing its addresses talks to the device. That's memory-mapped I/O, and it's how a
//! program with no operating system reaches the outside world.

const std = @import("std");

// #region map
/// QEMU's "virt" machine's addresses, so a program built for one runs on the other.
pub const ram_base: u32 = 0x8000_0000;
pub const uart_base: u32 = 0x1000_0000;
/// QEMU virt's "test finisher": write 0x5555 to switch the machine off (0x3333 with an exit code in the top half
/// for a failure). The same file stops itself on QEMU and here.
pub const finisher: u32 = 0x0010_0000;
/// The CLINT's timer: mtime counts up, and when it reaches mtimecmp, a timer interrupt is due.
pub const mtimecmp_addr: u32 = 0x0200_4000;
pub const mtime_addr: u32 = 0x0200_bff8;
// #endregion map

pub const Bus = struct {
    ram: []u8,
    /// Where the serial port's output goes (the terminal, or a buffer in the tests).
    console: *std.Io.Writer,
    /// Set when the machine is switched off: 0 for 0x5555 (success), or the code given with 0x3333.
    exit_code: ?u16 = null,
    // #region clint
    /// The timer. Here it counts instructions (the CPU adds one per step); QEMU's counts real time, at 10 MHz.
    mtime: u64 = 0,
    mtimecmp: u64 = std.math.maxInt(u64), // never, until a kernel sets it
    // #endregion clint

    // #region load
    pub fn load(bus: *Bus, comptime T: type, addr: u32) !T {
        if (addr >= ram_base) return std.mem.readInt(T, (try bus.ramSlice(addr, @sizeOf(T)))[0..@sizeOf(T)], .little);
        if (addr >= uart_base and addr < uart_base + 8) {
            // The line status register (offset 5): bit 5 "ready to send", bit 6 "all sent". Always ready here.
            return if (addr - uart_base == 5) 0x60 else 0;
        }
        if (T == u32) { // the timer's 64-bit registers, read as two 32-bit halves on a 32-bit CPU
            if (addr == mtime_addr) return @truncate(bus.mtime);
            if (addr == mtime_addr + 4) return @truncate(bus.mtime >> 32);
            if (addr == mtimecmp_addr) return @truncate(bus.mtimecmp);
            if (addr == mtimecmp_addr + 4) return @truncate(bus.mtimecmp >> 32);
        }
        return error.AccessFault;
    }
    // #endregion load

    pub fn store(bus: *Bus, comptime T: type, addr: u32, value: T) !void {
        if (addr == finisher and T == u32) {
            const v: u32 = value;
            bus.exit_code = if (v & 0xffff == 0x5555) 0 else @truncate(v >> 16);
            return error.Halt;
        }
        if (addr >= ram_base) return std.mem.writeInt(T, (try bus.ramSlice(addr, @sizeOf(T)))[0..@sizeOf(T)], value, .little);
        if (addr == uart_base) { // the transmit register: a byte written here is a byte sent
            bus.console.writeByte(@truncate(value)) catch return error.AccessFault;
            if (value == '\n') bus.console.flush() catch {};
            return;
        }
        if (addr > uart_base and addr < uart_base + 8) return; // the UART's other registers: settings, ignored
        if (T == u32 and addr >= mtimecmp_addr and addr < mtimecmp_addr + 8) {
            const v: u64 = @as(u32, value);
            bus.mtimecmp = if (addr == mtimecmp_addr) (bus.mtimecmp & 0xffff_ffff_0000_0000) | v else (bus.mtimecmp & 0xffff_ffff) | v << 32;
            return;
        }
        return error.AccessFault;
    }

    fn ramSlice(bus: *Bus, addr: u32, len: u32) ![]u8 {
        if (addr - ram_base > bus.ram.len - len) return error.AccessFault;
        return bus.ram[addr - ram_base ..][0..len];
    }
};
