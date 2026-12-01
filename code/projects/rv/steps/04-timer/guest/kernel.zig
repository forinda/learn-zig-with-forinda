//! A kernel: it runs in machine mode, starts a program in user mode, and from then on runs only when a trap brings
//! it back: a system call (`ecall`), or the program doing something it may not.

const std = @import("std");

const uart: [*]volatile u8 = @ptrFromInt(0x1000_0000);
const finisher: *volatile u32 = @ptrFromInt(0x0010_0000);
// #region clint
/// The CLINT's timer, at QEMU virt's addresses: the time now, and when to interrupt.
const mtime: *volatile u64 = @ptrFromInt(0x0200_bff8);
const mtimecmp: *volatile u64 = @ptrFromInt(0x0200_4000);
/// Between timer interrupts: 100 000 ticks (100 000 instructions on rv; 10 ms on QEMU's 10 MHz clock).
const interval = 100_000;
// #endregion clint

export fn _start() linksection(".text.start") callconv(.naked) noreturn {
    asm volatile (
        \\ la sp, stack_top
        \\ call kmain
    );
}

fn putc(c: u8) void {
    while (uart[5] & 0x20 == 0) {}
    uart[0] = c;
}

fn print(text: []const u8) void {
    for (text) |c| putc(c);
}

fn printHex(n: u32) void {
    print("0x");
    var shift: u5 = 28;
    while (true) : (shift -= 4) {
        putc("0123456789abcdef"[n >> shift & 0xf]);
        if (shift == 0) break;
    }
}

fn powerOff() noreturn {
    finisher.* = 0x5555;
    while (true) {}
}

// #region frame
/// The program's registers, saved on a trap so the kernel can use the CPU and then put them all back: x1 to x31 at
/// 4 bytes each (x0 is always zero; its place is unused).
const Frame = extern struct { x: [32]u32 };
var frame: Frame = undefined;
// #endregion frame

// #region save
/// "sw x1, 4(t6)" ... "sw x30, 120(t6)": written at compile time rather than by hand.
fn eachRegister(comptime op: []const u8) []const u8 {
    @setEvalBranchQuota(100_000); // formatting 30 lines at compile time takes more steps than the default allows
    comptime var text: []const u8 = "";
    inline for (1..31) |r| text = text ++ std.fmt.comptimePrint("{s} x{d}, {d}(t6)\n", .{ op, r, r * 4 });
    return text;
}

/// Where every trap lands. t6 is swapped with mscratch (which holds the frame's address), so there's one free
/// register to save the others through; then the kernel's handler runs on the kernel's stack; then everything is
/// put back and `mret` returns to the program as if nothing had happened.
fn trapEntry() align(4) callconv(.naked) void {
    asm volatile ("csrrw t6, mscratch, t6\n" ++ eachRegister("sw") ++
            \\ csrr t5, mscratch
            \\ sw t5, 124(t6)
            \\ csrw mscratch, t6
            \\ la sp, stack_top
            \\ mv a0, t6
            \\ call handleTrap
            \\ csrr t6, mscratch
        ++ "\n" ++ eachRegister("lw") ++
            \\ lw t6, 124(t6)
            \\ mret
    );
}
// #endregion save

var ticks: u32 = 0;

// #region handle
/// The kernel's side of a trap. mcause says why: its top bit set means an interrupt (7: the timer), 8 is an `ecall`
/// from user mode (a system call), anything else is the program doing something it may not, and it's stopped.
export fn handleTrap(f: *Frame) callconv(.c) void {
    const cause = csrRead("mcause");
    const at = csrRead("mepc");
    if (cause == 0x8000_0007) return timerTick(); // mepc is the instruction it interrupted: return to it
    if (cause == 8) {
        systemCall(f);
        csrWrite("mepc", at + 4); // return after the ecall, not to it
        return;
    }
    print("kernel: the program was stopped: cause ");
    printHex(cause);
    print(" at ");
    printHex(at);
    print(", mtval ");
    printHex(csrRead("mtval"));
    print("\n");
    powerOff();
}
// #endregion handle

// #region tick
/// The timer went off: the kernel has the CPU back, whatever the program was doing. Set the next tick; after five,
/// say how far the program got, and stop.
fn timerTick() void {
    ticks += 1;
    print("kernel: tick ");
    putc('0' + @as(u8, @intCast(ticks)));
    print("\n");
    if (ticks == 5) {
        print("kernel: five ticks; the program's counter is at ");
        printHex(counter);
        print("\n");
        powerOff();
    }
    mtimecmp.* = mtime.* + interval;
}
// #endregion tick

// #region syscalls
/// The system call number in a7, arguments in a0 to a2, the result back in a0: Linux's convention on RISC-V, and
/// Linux's numbers for write (64) and exit (93).
fn systemCall(f: *Frame) void {
    const a0 = f.x[10];
    switch (f.x[17]) {
        64 => { // write(fd, buffer, length): the program's bytes, to the serial port
            const bytes: [*]const u8 = @ptrFromInt(f.x[11]);
            print(bytes[0..f.x[12]]);
            f.x[10] = f.x[12];
        },
        93 => { // exit(code)
            print("kernel: the program exited with ");
            printHex(a0);
            print("\n");
            powerOff();
        },
        else => f.x[10] = @bitCast(@as(i32, -38)), // ENOSYS: no such system call
    }
}
// #endregion syscalls

fn csrRead(comptime name: []const u8) u32 {
    return asm volatile ("csrr %[v], " ++ name
        : [v] "=r" (-> u32),
    );
}

fn csrWrite(comptime name: []const u8, value: u32) void {
    asm volatile ("csrw " ++ name ++ ", %[v]"
        :
        : [v] "r" (value),
    );
}

var user_stack: [4096]u8 align(16) = undefined;

// #region kmain
export fn kmain() noreturn {
    print("kernel: starting the program in user mode\n");
    csrWrite("pmpaddr0", 0xffff_ffff); // QEMU checks memory protection for user mode: allow everything
    csrWrite("pmpcfg0", 0x1f); //         (read, write, execute; one region covering all addresses)
    csrWrite("mscratch", @intFromPtr(&frame));
    csrWrite("mtvec", @intFromPtr(&trapEntry));
    mtimecmp.* = mtime.* + interval; // the first tick
    csrWrite("mie", 0x80); //           timer interrupts on (MTIE); they're taken in user mode
    csrWrite("mepc", @intFromPtr(&userMain)); // where mret goes
    csrWrite("mstatus", 0); // MPP = 0: mret goes to user mode
    asm volatile (
        \\ mv sp, %[stack]
        \\ mret
        :
        : [stack] "r" (@intFromPtr(&user_stack) + user_stack.len),
    );
    unreachable;
}
// #endregion kmain

// #region user
/// The program, in user mode. It can't touch the serial port's settings or the control registers: everything goes
/// through system calls.
fn write(text: []const u8) void {
    _ = asm volatile ("ecall"
        : [ret] "={a0}" (-> u32),
        : [n] "{a7}" (64),
          [fd] "{a0}" (1),
          [buf] "{a1}" (@intFromPtr(text.ptr)),
          [len] "{a2}" (text.len),
        : .{ .memory = true });
}

/// Counted by the program, read by the kernel: volatile, so every count is a real store to memory.
var counter: u32 = 0;

/// A program that never gives the CPU back: no system call, no end. Only the timer takes it away.
fn userMain() callconv(.c) noreturn {
    write("program: counting, and never stopping\n");
    const c: *volatile u32 = &counter;
    while (true) c.* += 1;
}
// #endregion user
