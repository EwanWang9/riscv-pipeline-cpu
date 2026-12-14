#!/bin/sh
# 把 board_demo.S 汇编成 IMEM 初始化文件 board_demo.mem（每行一个 32 位十六进制字）
# 需要 RISC-V 工具链：Ubuntu 上 apt install gcc-riscv64-unknown-elf
set -e
cd "$(dirname "$0")"

PREFIX=${PREFIX:-riscv64-unknown-elf-}

${PREFIX}as -march=rv32i -mabi=ilp32 -o board_demo.o board_demo.S
${PREFIX}ld -m elf32lriscv -Ttext=0x00000000 -o board_demo.elf board_demo.o
${PREFIX}objcopy -O binary board_demo.elf board_demo.bin
od -An -v -t x4 -w4 board_demo.bin | tr -d ' ' > board_demo.mem
${PREFIX}objdump -d -M no-aliases board_demo.elf > board_demo.lst

rm -f board_demo.o board_demo.bin
echo "生成 board_demo.mem：$(wc -l < board_demo.mem) 条指令"
