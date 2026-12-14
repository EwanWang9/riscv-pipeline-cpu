/* RV32I 启动代码：从复位 PC=0 执行，不依赖 OS、CSR 或异常处理。 */
    .option norvc
    .option norelax
    .section .text.start, "ax", @progbits
    .balign 4
    .globl _start
    .type _start, @function

_start:
    /* 栈顶由 link.ld 给出，保持 RISC-V ABI 要求的 16 字节对齐。 */
    la      sp, __stack_top

    /* .rodata/.data 已预装到 DMEM；这里只按 32 位字清零 .bss。 */
    la      t0, __bss_start
    la      t1, __bss_end
1:
    bgeu    t0, t1, 2f
    sw      zero, 0(t0)
    addi    t0, t0, 4
    j       1b
2:
    li      a0, 0
    li      a1, 0
    call    main

    /* main 的 int 返回值在 a0；整字写 EXIT，不使用 ecall/ebreak。 */
    li      t0, 0x8000001c
    sw      a0, 0(t0)

    .globl _halt
_halt:
    j       _halt

    .size _start, . - _start
    .section .note.GNU-stack, "", @progbits
