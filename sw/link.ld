/* 与 docs/memory_map.md 一致。修改地址/容量时必须同步硬件与文档。 */
OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY
{
    IMEM (rx) : ORIGIN = 0x00000000, LENGTH = 16K
    DMEM (rw) : ORIGIN = 0x00010000, LENGTH = 16K
}

/* 为栈预留 1KB；超出这个预留量的动态栈使用不在链接器检查范围内。 */
__stack_size   = 1024;
__stack_top    = ORIGIN(DMEM) + LENGTH(DMEM);
__stack_bottom = __stack_top - __stack_size;

SECTIONS
{
    .text ORIGIN(IMEM) :
    {
        KEEP(*(.text.start))
        *(.text .text.*)
        . = ALIGN(4);
    } > IMEM

    /* 哈佛结构：load/store 不能读取 IMEM，常量必须放在 DMEM。 */
    .rodata ORIGIN(DMEM) :
    {
        *(.rodata .rodata.* .srodata .srodata.*)
        . = ALIGN(4);
    } > DMEM

    .data : ALIGN(4)
    {
        __data_start = .;
        *(.data .data.* .sdata .sdata.*)
        . = ALIGN(4);
        __data_end = .;
    } > DMEM

    .bss (NOLOAD) : ALIGN(4)
    {
        __bss_start = .;
        *(.bss .bss.* .sbss .sbss.*)
        *(COMMON)
        . = ALIGN(4);
        __bss_end = .;
    } > DMEM

    .stack __stack_bottom (NOLOAD) :
    {
        . += __stack_size;
    } > DMEM

    .riscv.attributes 0 : { *(.riscv.attributes) }

    /DISCARD/ :
    {
        *(.comment .note .note.* .eh_frame .eh_frame.*)
    }
}

ASSERT(_start == ORIGIN(IMEM), "_start must match reset PC 0x00000000")
ASSERT(SIZEOF(.text) <= LENGTH(IMEM), "Program exceeds 16KB IMEM")
ASSERT(__bss_end <= __stack_bottom, "DMEM data overlaps reserved 1KB stack")
ASSERT((__stack_top & 15) == 0, "Stack top must be 16-byte aligned")
