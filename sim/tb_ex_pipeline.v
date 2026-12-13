`timescale 1ns/1ps

// 通过 CPU 顶层运行一段程序，检查前递、暂停和跳转冲刷。
module tb_ex_pipeline;

    reg clk = 1'b0;
    reg rst = 1'b1;
    integer stalls = 0;
    integer errors = 0;
    integer index;
    wire [15:0] led;
    wire [15:0] seg_value;
    wire exit_valid;
    wire [31:0] exit_code;

    always #5 clk = ~clk;

    cpu_top #(
        .IMEM_DEPTH(64), .IMEM_INIT_FILE(""),
        .DMEM_DEPTH(64), .DMEM_INIT_FILE("")
    ) dut (
        .clk(clk), .rst(rst), .sw(16'd0), .btn(4'd0),
        .led(led), .seg_value(seg_value), .exit_valid(exit_valid), .exit_code(exit_code)
    );

    task check_word(input [31:0] actual, input [31:0] expected, input [8*32-1:0] name);
        begin
            if (actual !== expected) begin
                $display("FAIL [%0s]: actual=%h expected=%h", name, actual, expected);
                errors = errors + 1;
            end
        end
    endtask

    always @(posedge clk) begin
        if (!rst && dut.stall) stalls <= stalls + 1;
    end

    initial begin
        #1;
        for (index = 0; index < 64; index = index + 1) begin
            dut.u_if.u_imem.mem[index] = 32'h0000_0013;
            dut.u_mem.u_dmem.mem[index] = 32'b0;
        end

        dut.u_mem.u_dmem.mem[0] = 32'd7;
        dut.u_mem.u_dmem.mem[3] = 32'hABCD_1234;
        dut.u_mem.u_dmem.mem[4] = 32'h0000_8000;

        dut.u_if.u_imem.mem[ 0] = 32'h80000537;  // lui x10, 0x80000
        dut.u_if.u_imem.mem[ 1] = 32'h000105b7;  // lui x11, 0x10
        dut.u_if.u_imem.mem[ 2] = 32'h00100093;  // addi x1, x0, 1
        dut.u_if.u_imem.mem[ 3] = 32'h00408093;  // addi x1, x1, 4
        dut.u_if.u_imem.mem[ 4] = 32'h00108133;  // add x2, x1, x1
        dut.u_if.u_imem.mem[ 5] = 32'h0005a183;  // lw x3, 0(x11)
        dut.u_if.u_imem.mem[ 6] = 32'h00218233;  // add x4, x3, x2
        dut.u_if.u_imem.mem[ 7] = 32'h0045a223;  // sw x4, 4(x11)
        dut.u_if.u_imem.mem[ 8] = 32'h0045a283;  // lw x5, 4(x11)
        dut.u_if.u_imem.mem[ 9] = 32'h0055a423;  // sw x5, 8(x11)
        dut.u_if.u_imem.mem[10] = 32'h01100313;  // addi x6, x0, 17
        dut.u_if.u_imem.mem[11] = 32'h00628463;  // beq x5, x6, +8
        dut.u_if.u_imem.mem[12] = 32'h0005a623;  // sw x0, 12(x11) 被冲刷
        dut.u_if.u_imem.mem[13] = 32'h00100393;  // addi x7, x0, 1
        dut.u_if.u_imem.mem[14] = 32'h00039463;  // bne x7, x0, +8
        dut.u_if.u_imem.mem[15] = 32'h00000213;  // addi x4, x0, 0 被冲刷
        dut.u_if.u_imem.mem[16] = 32'h05100413;  // addi x8, x0, 0x51
        dut.u_if.u_imem.mem[17] = 32'h000404e7;  // jalr x9, 0(x8)
        dut.u_if.u_imem.mem[18] = 32'h0005a623;  // sw x0, 12(x11) 被冲刷
        dut.u_if.u_imem.mem[19] = 32'h00000213;  // addi x4, x0, 0 被冲刷
        dut.u_if.u_imem.mem[20] = 32'h0080066f;  // jal x12, +8
        dut.u_if.u_imem.mem[21] = 32'h00000213;  // addi x4, x0, 0 被冲刷
        dut.u_if.u_imem.mem[22] = 32'h0005a683;  // lw x13, 0(x11)
        dut.u_if.u_imem.mem[23] = 32'h00d00713;  // addi x14, x0, 13 无数据依赖
        dut.u_if.u_imem.mem[24] = 32'h01158783;  // lb x15, 17(x11)
        dut.u_if.u_imem.mem[25] = 32'h00178813;  // addi x16, x15, 1
        dut.u_if.u_imem.mem[26] = 32'h00452023;  // sw x4, 0(x10) LED
        dut.u_if.u_imem.mem[27] = 32'h00052e23;  // sw x0, 28(x10) EXIT
        dut.u_if.u_imem.mem[28] = 32'h0000006f;  // jal x0, 0

        repeat (2) @(negedge clk);
        rst = 1'b0;
    end

    initial begin
        repeat (100) begin
            @(posedge clk);
            #1;
            if (exit_valid) begin
                check_word(exit_code, 32'd0, "EXIT");
                check_word({16'b0, led}, 32'd17, "LED");
                check_word(stalls, 32'd3, "load-use stalls");
                check_word(dut.u_rf.regs[2], 32'd10, "two MEM operands");
                check_word(dut.u_rf.regs[4], 32'd17, "load-use and flush");
                check_word(dut.u_rf.regs[9], 32'h0000_0048, "JALR PC+4");
                check_word(dut.u_rf.regs[12], 32'h0000_0054, "JAL PC+4");
                check_word(dut.u_rf.regs[14], 32'd13, "immediate not rs2");
                check_word(dut.u_rf.regs[16], 32'hFFFF_FF81, "signed byte forwarding");
                check_word(dut.u_mem.u_dmem.mem[1], 32'd17, "ALU to Store");
                check_word(dut.u_mem.u_dmem.mem[2], 32'd17, "Load to Store");
                check_word(dut.u_mem.u_dmem.mem[3], 32'hABCD_1234, "flushed Store");
                if (errors == 0) $display("PASS: EX pipeline tests passed");
                else             $display("FAIL: %0d EX pipeline check(s) failed", errors);
                $finish;
            end
        end
        $display("FAIL: timeout waiting for EXIT");
        $finish;
    end

endmodule
