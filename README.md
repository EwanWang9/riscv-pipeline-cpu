# RISC-V 五级流水线 CPU（Basys3）

在 Basys3（Artix-7 XC7A35T）上实现一个 RV32I 五级流水线 CPU，目标是能运行 C 程序。

## 目录结构

```
rtl/
  if/    取指：PC、指令存储器、IF/ID 寄存器            （A）
  id/    译码：decoder、imm_gen、rf、ID/EX 寄存器        （B）
  ex/    执行：ALU、分支比较/目标、前递、冒险检测、EX/MEM （C）
  mem/   访存：数据存储器、MMIO、MEM/WB 寄存器          （A）
  wb/    写回                                          （A）
  top/   顶层连线                                       （A）
sim/     自检 testbench                                 （C）
sw/      链接脚本、启动代码、C 测试程序、.mem 生成       （B）
constr/  Basys3 约束文件（.xdc）                         （A）
docs/    接口约定与协作文档
```

## 命名与编码约定

信号命名沿用 `rtl/id/id_decoder.v`，顶层用 `_id`、`_ex`、`_mem`、`_wb` 后缀区分流水级。

| 信号 | 编码 |
|---|---|
| `alu_op[3:0]` | ADD=0, SUB=1, AND=2, OR=3, XOR=4, SLL=5, SRL=6, SRA=7, SLT=8, SLTU=9, PASS_B=10 |
| `load_type[1:0]` | W=00, H=01, B=10（Store 共用） |
| `wb_sel[1:0]` | WB_ALU=00, WB_RAM=01, WB_PC4=10 |
| `branch_type[2:0]` | 沿用 funct3 |

## 仿真

`sim/` 下的 8 个 Verilog testbench 可分别作为仿真顶层。整机和板级用例在 testbench 内装入 RV32I 指令及初始数据，无需生成或读取 `.mem` 文件。上板程序由 `sw/` 和 Vivado 构建脚本处理。

| 仿真顶层 | 验证内容 |
|---|---|
| `tb_if_stage` | 取指、暂停与重定向 |
| `tb_id_stage` | 译码、立即数、寄存器堆与 ID/EX |
| `tb_ex_stage` | ALU、分支与跳转、EX/MEM |
| `tb_ex_hazard` | 前递优先级与 Load-use 冒险 |
| `tb_mem_wb` | 访存、写回、MMIO 与无效访问 |
| `tb_cpu_pipeline` | 整机前递、暂停与冲刷 |
| `tb_cpu_program` | RV32I 指令写回、循环求和与 EXIT |
| `tb_basys3_top` | 板级复位、开关、按键、LED 与数码管 |

在仓库根目录使用 Icarus Verilog 运行整机用例：

```bash
iverilog -g2012 -s tb_cpu_program -o tb_cpu_program.vvp rtl/*/*.v sim/tb_cpu_program.v
vvp tb_cpu_program.vvp
```

## 待全组确认

- [ ] 各流水线寄存器的字段与归属（每级包含 `valid` 位）
- [x] 内存地图：见 [docs/memory_map.md](docs/memory_map.md)
- [ ] 气泡与冲刷使用 NOP（`32'h00000013`）或 `valid=0`
- [x] 程序结束方式：写 `EXIT` 寄存器（见内存地图第 4 节）
- [ ] `ecall` / `ebreak` / `fence` 的其余处理方式

## 协作流程

1. 每人在自己的分支上开发（如 `feat/if-pc`），完成后提 Pull Request。
2. 合并前至少有一位组员看过。
3. 修改接口信号（名称、位宽、编码）时，同步更新本 README。
