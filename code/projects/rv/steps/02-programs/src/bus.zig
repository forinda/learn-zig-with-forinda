//! The bus: every load and store goes here, and the address decides where it lands. RAM is one range; a device is
//! another, and reading or writing its addresses talks to the device. That's memory-mapped I/O, and it's how a
//! program with no operating system reaches the outside world.

const std = @import("std");

// #region map
/// QEMU's "virt" machine's addresses, so a program built for one runs on the other.
pub const ram_base: u32 = 0x8000_0000;
pub const uart_base: u32 = 0x1000_0000;
// #endregion map

pub const Bus = struct {
    ram: []u8,
    /// Where the serial port's output goes (the terminal, or a buffer in the tests).
    console: *std.Io.Writer,

    // #region load
    pub fn load(bus: *Bus, comptime T: type, addr: u32) !T {
        if (addr >= ram_base) return std.mem.readInt(T, (try bus.ramSlice(addr, @sizeOf(T)))[0..@sizeOf(T)], .little);
        if (addr >= uart_base and addr < uart_base + 8) {
            // The line status register (offset 5): bit 5 "ready to send", bit 6 "all sent". Always ready here.
            return if (addr - uart_base == 5) 0x60 else 0;
        }
        return error.AccessFault;
    }
    // #endregion load

    pub fn store(bus: *Bus, comptime T: type, addr: u32, value: T) !void {
        if (addr >= ram_base) return std.mem.writeInt(T, (try bus.ramSlice(addr, @sizeOf(T)))[0..@sizeOf(T)], value, .little);
        if (addr == uart_base) { // the transmit register: a byte written here is a byte sent
            bus.console.writeByte(@truncate(value)) catch return error.AccessFault;
            if (value == '\n') bus.console.flush() catch {};
            return;
        }
        if (addr > uart_base and addr < uart_base + 8) return; // the UART's other registers: settings, ignored
        return error.AccessFault;
    }

    fn ramSlice(bus: *Bus, addr: u32, len: u32) ![]u8 {
        if (addr - ram_base > bus.ram.len - len) return error.AccessFault;
        return bus.ram[addr - ram_base ..][0..len];
    }
};
