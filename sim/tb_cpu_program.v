// 整机程序测试：把 sw/ 构建出的 imem.mem / dmem.mem 装进 cpu_top，运行到程序写 EXIT 为止
//
// 按 docs/memory_map.md 第 4 节的约定：
//   检测到 EXIT 写入后，打印退出码、周期数、退休指令数和全部寄存器，然后结束仿真。
//   退出码 0 表示通过。
//
// 运行（在仓库根目录，先执行 make -C sw）：
//   iverilog -g2012 -o sim/tb_cpu_program.vvp sim/tb_cpu_program.v rtl/*/*.v
//   vvp sim/tb_cpu_program.vvp +IMEM=sw/build/test/imem.mem +DMEM=sw/build/test/dmem.mem
//
// 可选参数：+MAX_CYCLES=200000（超时周期数）
`timescale 1ns/1ps

module tb_cpu_program;

    reg clk = 0, rst = 1;
    always #10 clk = ~clk;              // 50MHz

    wire [15:0] led, seg_value;
    wire        exit_valid;
    wire [31:0] exit_code;

    cpu_top #(
        .IMEM_INIT_FILE (""),           // 由下面的 $readmemh 按命令行参数装载
        .DMEM_INIT_FILE ("")
    ) dut (
        .clk(clk), .rst(rst),
        .sw(16'h0000), .btn(4'h0),
        .led(led), .seg_value(seg_value),
        .exit_valid(exit_valid), .exit_code(exit_code)
    );

    reg [8*256-1:0] imem_file, dmem_file;
    integer max_cycles, cycles, retired, i;

    initial begin
        if (!$value$plusargs("IMEM=%s", imem_file)) imem_file = "sw/build/test/imem.mem";
        if (!$value$plusargs("DMEM=%s", dmem_file)) dmem_file = "sw/build/test/dmem.mem";
        if (!$value$plusargs("MAX_CYCLES=%d", max_cycles)) max_cycles = 200000;

        $readmemh(imem_file, dut.u_if.u_imem.mem);
        $readmemh(dmem_file, dut.u_mem.u_dmem.mem);
        $display("IMEM: %0s", imem_file);
        $display("DMEM: %0s", dmem_file);

        repeat (3) @(posedge clk);
        @(negedge clk) rst = 0;
    end

    // 统计周期数和退休（真正写回或完成）的指令数
    always @(posedge clk) begin
        if (rst) begin
            cycles  <= 0;
            retired <= 0;
        end else begin
            cycles <= cycles + 1;
            if (dut.u_mem.valid_wb) retired <= retired + 1;
        end
    end

    always @(posedge clk) begin
        if (!rst && exit_valid) begin
            #1;
            $display("--------------------------------------------------");
            $display("程序结束：EXIT = %0d (0x%08h)", exit_code, exit_code);
            $display("周期数 %0d，退休指令 %0d，CPI = %0.2f",
                     cycles, retired, retired ? (1.0 * cycles) / retired : 0.0);
            $display("LED = %04h，SEG = %04h", led, seg_value);
            for (i = 0; i < 32; i = i + 4)
                $display("x%-2d %08h   x%-2d %08h   x%-2d %08h   x%-2d %08h",
                         i,   dut.u_rf.regs[i],   i+1, dut.u_rf.regs[i+1],
                         i+2, dut.u_rf.regs[i+2], i+3, dut.u_rf.regs[i+3]);
            $display("--------------------------------------------------");
            if (exit_code == 0) $display("PASS：程序返回 0");
            else                $display("FAIL：程序返回 %0d", exit_code);
            $finish;
        end
        if (!rst && cycles >= max_cycles) begin
            $display("FAIL：%0d 个周期内程序没有写 EXIT（死循环或跑飞？）", max_cycles);
            $display("当前 IF 阶段 PC = %08h", dut.u_if.u_pc.pc);
            $finish;
        end
    end

endmodule
