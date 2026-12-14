# 上板演示程序（纯汇编，不依赖 C 工具链）
#
#   LED      始终显示拨码开关的状态
#   数码管    默认显示计数器 CYCLE >> 22（50MHz 下约每秒加 12）
#   按住 BTNU 数码管改为显示拨码开关的值
#   按下 BTND 向 EXIT 写入 0xAA：数码管显示 00AA、最右边小数点亮，程序停止
#   按下 BTNC 复位，程序重新开始
#
# MMIO 地址见 docs/memory_map.md。构建：./build.sh

    .section .text
    .globl _start
_start:
    lui   s0, 0x80000          # s0 = 0x8000_0000，MMIO 基地址

loop:
    lw    t0, 4(s0)            # t0 = SW
    sw    t0, 0(s0)            # LED = SW

    lw    t1, 12(s0)           # t1 = BTN = {BTNR, BTNL, BTND, BTNU}
    andi  t2, t1, 2            # BTND
    bnez  t2, finish
    andi  t2, t1, 1            # BTNU
    bnez  t2, show_sw

    lw    t3, 24(s0)           # t3 = CYCLE
    srli  t3, t3, 22
    sw    t3, 8(s0)            # SEG = CYCLE >> 22
    j     loop

show_sw:
    sw    t0, 8(s0)            # SEG = SW
    j     loop

finish:
    li    t4, 0xAA
    sw    t4, 28(s0)           # EXIT = 0xAA

halt:
    j     halt
