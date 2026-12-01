//! A program for the machine rv builds: no operating system, nothing but the CPU, memory and a serial port.

/// The serial port (a 16550 UART, at QEMU's virt address): write a byte to it and it appears on the console.
const uart: [*]volatile u8 = @ptrFromInt(0x1000_0000);

// #region start
/// The first instruction run: set the stack pointer (nothing has yet), call main, then switch the machine off by
/// writing 0x5555 to QEMU's test finisher. `naked`: no prologue, because there's no stack until this sets one.
export fn _start() linksection(".text.start") callconv(.naked) noreturn {
    asm volatile (
        \\ la sp, stack_top
        \\ call main
        \\ li t0, 0x100000
        \\ li t1, 0x5555
        \\ sw t1, 0(t0)
        \\ 1: j 1b
    );
}
// #endregion start

// #region putc
fn putc(c: u8) void {
    while (uart[5] & 0x20 == 0) {} // the line status register: wait until it can take a byte
    uart[0] = c;
}
// #endregion putc

export fn main() void {
    for ("Hello from RISC-V!\n") |c| putc(c);
    var n: u32 = 1;
    for (0..10) |_| n *= 3; // no multiply instruction in RV32I: Zig calls its own software multiply
    for ("3^10 = ") |c| putc(c);
    var digits: [10]u8 = undefined;
    var i: usize = digits.len;
    while (true) {
        i -= 1;
        digits[i] = '0' + @as(u8, @intCast(n % 10));
        n /= 10;
        if (n == 0) break;
    }
    for (digits[i..]) |c| putc(c);
    putc('\n');
}
