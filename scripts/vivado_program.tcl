# 把 build/basys3_top.bit 下载到通过 USB 连接的 Basys3
#
# 用法：vivado -mode batch -source scripts/vivado_program.tcl
# （等同于在 Hardware Manager 里 Open Target → Auto Connect → Program Device）

set root [file normalize [file join [file dirname [info script]] ..]]
set bit  [file join $root build basys3_top.bit]

open_hw_manager
connect_hw_server
open_hw_target

set dev [lindex [get_hw_devices xc7a35t*] 0]
current_hw_device $dev
set_property PROGRAM.FILE $bit $dev
program_hw_devices $dev

puts "已下载：$bit"
close_hw_manager
