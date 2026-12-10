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
sim/     testbench 与仿真脚本                            （C）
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
