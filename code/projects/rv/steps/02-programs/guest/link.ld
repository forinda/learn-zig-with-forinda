/* Where everything goes in the machine's memory: code from the start of RAM (0x80000000, where QEMU's virt
   machine jumps too), then constants, data and zeroed data, then 16 KB for the stack. */
ENTRY(_start)
SECTIONS {
    . = 0x80000000;
    .text : { *(.text.start) *(.text*) }
    .rodata : { *(.rodata*) *(.srodata*) }
    .data : { *(.data*) *(.sdata*) }
    .bss : { *(.bss*) *(.sbss*) }
    . = ALIGN(16);
    . += 16 * 1024;
    stack_top = .;
}
