# Vivado 一键构建（非工程模式）：综合 → 实现 → 时序报告 → 比特流
#
# 用法（在任意目录）：
#   vivado -mode batch -source scripts/vivado_build.tcl
#   vivado -mode batch -source scripts/vivado_build.tcl -tclargs <imem.mem> [<dmem.mem>]
#
# 不带参数时使用上板演示程序 sw/board_demo/board_demo.mem。
# 输出在 build/ 目录：
#   basys3_top.bit         比特流
#   timing_summary.rpt     时序总结（看 WNS 是否 >= 0）
#   timing_paths.rpt       最差的 10 条路径详情
#   utilization.rpt        资源占用

set root [file normalize [file join [file dirname [info script]] ..]]
set part xc7a35tcpg236-1
set out  [file join $root build]
file mkdir $out
cd $out

# ---------------- 存储器初始化文件 ----------------
# basys3_top 默认读取 imem.mem / dmem.mem，这里把指定的程序复制成这两个名字
if {$argc >= 1} {
    set imem_src [file normalize [lindex $argv 0]]
} else {
    set imem_src [file join $root sw board_demo board_demo.mem]
}
file copy -force $imem_src [file join $out imem.mem]

if {$argc >= 2} {
    file copy -force [file normalize [lindex $argv 1]] [file join $out dmem.mem]
} else {
    set f [open [file join $out dmem.mem] w]
    puts $f "00000000"
    close $f
}
puts "IMEM 程序：$imem_src"

# ---------------- 读入源文件 ----------------
read_verilog [glob [file join $root rtl * *.v]]
read_xdc     [file join $root constr basys3.xdc]
read_mem     [list [file join $out imem.mem] [file join $out dmem.mem]]

# ---------------- 综合与实现 ----------------
synth_design -top basys3_top -part $part
report_utilization -file utilization_synth.rpt

opt_design
place_design
phys_opt_design
route_design

# ---------------- 报告 ----------------
report_timing_summary -max_paths 10 -file timing_summary.rpt
report_timing -setup -max_paths 10 -nworst 1 -sort_by slack -file timing_paths.rpt
report_utilization -file utilization.rpt
report_drc -file drc.rpt

set worst [get_timing_paths -setup -max_paths 1 -nworst 1]
set wns   [get_property SLACK $worst]
puts "=================================================="
puts " WNS（建立时间最差裕量）= $wns ns"
puts " 最差路径：[get_property STARTPOINT_PIN $worst]"
puts "        →  [get_property ENDPOINT_PIN $worst]"
if {$wns >= 0} {
    puts " 时序满足"
} else {
    puts " 时序不满足！详见 build/timing_paths.rpt"
}
puts "=================================================="

# ---------------- 比特流 ----------------
write_bitstream -force basys3_top.bit
puts "比特流：[file join $out basys3_top.bit]"
