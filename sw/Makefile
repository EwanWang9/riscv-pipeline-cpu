# 在 sw/ 中运行 make；也可以在仓库根目录运行 make -C sw。
# 编译器前缀含 riscv64 也可以生成 RV32I，实际目标由 ARCH_FLAGS 指定。
APP         ?= signed16_v3
CROSS       ?= riscv64-unknown-elf-
PYTHON      ?= python3
SRCS        ?= $(APP).c
OPT         ?= -O1

CC          := $(CROSS)gcc
OBJCOPY     := $(CROSS)objcopy
OBJDUMP     := $(CROSS)objdump
SIZE        := $(CROSS)size

BUILD_DIR   := build/$(APP)
ELF         := $(BUILD_DIR)/program.elf
MAP         := $(BUILD_DIR)/program.map
CONFIG      := $(BUILD_DIR)/.config
OBJECTS     := $(BUILD_DIR)/start.o $(patsubst %.c,$(BUILD_DIR)/%.o,$(SRCS))

ARCH_FLAGS  := -march=rv32i -mabi=ilp32 -mno-relax -msmall-data-limit=0 -mstrict-align
COMMON      := $(ARCH_FLAGS) $(OPT) -g -ffreestanding -fno-builtin \
               -fno-pic -fno-pie -fno-common -fno-stack-protector \
               -fno-unwind-tables -fno-asynchronous-unwind-tables \
               -ffunction-sections -fdata-sections
CFLAGS      := $(COMMON) -std=c11 -Wall -Wextra -Werror -MMD -MP
ASFLAGS     := $(ARCH_FLAGS) -g -MMD -MP
LDFLAGS     := $(ARCH_FLAGS) -nostdlib -nostartfiles -static \
               -Wl,--no-relax,--gc-sections,--build-id=none \
               -Wl,-T,link.ld,-Map,$(MAP)
# libgcc 提供必要的整数运算辅助函数；不包含 printf 等 C 标准库设施。
LDLIBS      ?= -lgcc

.DEFAULT_GOAL := all
.DELETE_ON_ERROR:
.PHONY: all clean check-tools help FORCE

all: $(BUILD_DIR)/imem.mem $(BUILD_DIR)/dmem.mem $(BUILD_DIR)/program.dis

help:
	@printf '%s\n' 'make                    Build signed16_v3.c into build/signed16_v3/' \
	  'make APP=stress         Build stress.c into build/stress/' \
	  'make APP=demo SRCS="demo.c helper.c"' \
	  'make CROSS=riscv32-unknown-elf-' \
	  'make OPT=-O0            Rebuild using a different optimization level' \
	  'make check-tools        Check required programs' \
	  'make clean              Remove generated build/ files'

check-tools:
	@command -v $(CC) >/dev/null || { echo 'Missing $(CC): install a RISC-V bare-metal toolchain.'; exit 1; }
	@command -v $(OBJCOPY) >/dev/null || { echo 'Missing $(OBJCOPY)'; exit 1; }
	@command -v $(OBJDUMP) >/dev/null || { echo 'Missing $(OBJDUMP)'; exit 1; }
	@command -v $(SIZE) >/dev/null || { echo 'Missing $(SIZE)'; exit 1; }
	@$(PYTHON) -c 'import sys; assert sys.version_info >= (3, 10), "Python 3.10+ required"'

$(BUILD_DIR):
	mkdir -p $@

# 配置有变化才更新时间戳，让 OPT/CROSS/SRCS 改变后也能正确重新构建。
$(CONFIG): FORCE | $(BUILD_DIR) check-tools
	@printf '%s\n' '$(CC)' '$(CFLAGS)' '$(CPPFLAGS)' '$(ASFLAGS)' '$(LDFLAGS)' '$(LDLIBS)' '$(SRCS)' > $@.tmp
	@if cmp -s $@.tmp $@; then rm -f $@.tmp; else mv $@.tmp $@; fi

FORCE:

$(BUILD_DIR)/start.o: start.S $(CONFIG)
	$(CC) $(ASFLAGS) -c $< -o $@

$(BUILD_DIR)/%.o: %.c $(CONFIG)
	mkdir -p $(dir $@)
	$(CC) $(CFLAGS) $(CPPFLAGS) -c $< -o $@

$(ELF): $(OBJECTS) link.ld $(CONFIG)
	$(CC) $(LDFLAGS) $(OBJECTS) $(LDLIBS) -o $@
	$(SIZE) $@

$(BUILD_DIR)/imem.bin: $(ELF)
	$(OBJCOPY) -O binary --only-section=.text $< $@

# objcopy 保留 .rodata 与 .data 之间的地址间隙，并用 0 填充。
# link.ld 把首个有内容的数据节放在 DMEM 起始地址。
$(BUILD_DIR)/dmem.bin: $(ELF)
	$(OBJCOPY) -O binary --gap-fill=0 --only-section=.rodata --only-section=.data $< $@

$(BUILD_DIR)/imem.mem: $(BUILD_DIR)/imem.bin bin2mem.py
	$(PYTHON) bin2mem.py $< $@ --size-bytes 16384 --fill-word 0x00000013 --require-word-aligned

$(BUILD_DIR)/dmem.mem: $(BUILD_DIR)/dmem.bin bin2mem.py
	$(PYTHON) bin2mem.py $< $@ --size-bytes 16384 --fill-word 0

$(BUILD_DIR)/program.dis: $(ELF)
	$(OBJDUMP) -d -S -M no-aliases $< > $@

clean:
	rm -rf build

-include $(OBJECTS:.o=.d)
