`timescale 1ns/1ps

// 前半段逐条检查整数运算和访存结果，后半段通过子程序累加 64 个有符号数。
module tb_cpu_program;
    reg clk = 0, rst = 1;
    wire exit_valid;
    wire [31:0] exit_code;
    wire [15:0] led, seg_value;
    integer i, cycles, retired, stalls, redirects;
    integer expected_sum;

    always #10 clk = ~clk;

    cpu_top #(
        .IMEM_DEPTH(128), .IMEM_INIT_FILE(""),
        .DMEM_DEPTH(128), .DMEM_INIT_FILE("")
    ) dut (
        .clk(clk), .rst(rst), .sw(16'b0), .btn(4'b0),
        .led(led), .seg_value(seg_value), .exit_valid(exit_valid), .exit_code(exit_code)
    );

    // 顺序段按 PC 建立写回期望值，重复写同一目的寄存器时逐条比较。
    reg [31:0] expected_data [0:127];
    reg [4:0] expected_rd [0:127];
    reg pending [0:127];
    integer word_index;

    task check_result(input [31:0] actual, input [31:0] expected, input [8*32-1:0] name);
        begin
            if (actual !== expected) begin
                $display("FAIL [%0s] actual=%h expected=%h", name, actual, expected);
                $finish;
            end
        end
    endtask

    task write_op(input integer index, input [31:0] instr, input [4:0] rd, input [31:0] result);
        begin
            dut.u_if.u_imem.mem[index] = instr;
            expected_rd[index] = rd;
            expected_data[index] = result;
            pending[index] = 1;
        end
    endtask

    initial begin
        for (i = 0; i < 128; i = i + 1) begin
            dut.u_if.u_imem.mem[i] = 32'h0000_0013;
            dut.u_mem.u_dmem.mem[i] = 0;
            pending[i] = 0;
        end
        expected_sum = 0;
        for (i = 0; i < 64; i = i + 1) begin
            dut.u_mem.u_dmem.mem[4+i] = i - 16;
            expected_sum = expected_sum + i - 16;
        end

        // x1 为数据区基址，x2 = -8，x3 = 2。
        write_op( 0, 32'h000100B7,  1, 32'h00010000);   // lui x1, 0x10
        write_op( 1, 32'hFF800113,  2, 32'hFFFFFFF8);   // addi x2, x0, -8
        write_op( 2, 32'h00200193,  3, 32'h00000002);   // addi x3, x0, 2
        write_op( 3, 32'h00001217,  4, 32'h0000100C);   // auipc x4, 1
        write_op( 4, 32'h00310233,  4, 32'hFFFFFFFA);   // add x4, x2, x3
        write_op( 5, 32'h40310233,  4, 32'hFFFFFFF6);   // sub x4, x2, x3
        write_op( 6, 32'h00311233,  4, 32'hFFFFFFE0);   // sll x4, x2, x3
        write_op( 7, 32'h00312233,  4, 32'h00000001);   // slt x4, x2, x3
        write_op( 8, 32'h00313233,  4, 32'h00000000);   // sltu x4, x2, x3
        write_op( 9, 32'h00314233,  4, 32'hFFFFFFFA);   // xor x4, x2, x3
        write_op(10, 32'h00315233,  4, 32'h3FFFFFFE);   // srl x4, x2, x3
        write_op(11, 32'h40315233,  4, 32'hFFFFFFFE);   // sra x4, x2, x3
        write_op(12, 32'h00316233,  4, 32'hFFFFFFFA);   // or x4, x2, x3
        write_op(13, 32'h00317233,  4, 32'h00000000);   // and x4, x2, x3
        write_op(14, 32'h00211213,  4, 32'hFFFFFFE0);   // slli x4, x2, 2
        write_op(15, 32'h00212213,  4, 32'h00000001);   // slti x4, x2, 2
        write_op(16, 32'h00213213,  4, 32'h00000000);   // sltiu x4, x2, 2
        write_op(17, 32'h00214213,  4, 32'hFFFFFFFA);   // xori x4, x2, 2
        write_op(18, 32'h00215213,  4, 32'h3FFFFFFE);   // srli x4, x2, 2
        write_op(19, 32'h40215213,  4, 32'hFFFFFFFE);   // srai x4, x2, 2
        write_op(20, 32'h00216213,  4, 32'hFFFFFFFA);   // ori x4, x2, 2
        write_op(21, 32'h00217213,  4, 32'h00000000);   // andi x4, x2, 2

        // 字节写和半字写组合成 0xFFF8_02F8。
        dut.u_if.u_imem.mem[22] = 32'h0020A023;         // sw x2, 0(x1)
        dut.u_if.u_imem.mem[23] = 32'h003080A3;         // sb x3, 1(x1)
        dut.u_if.u_imem.mem[24] = 32'h00209123;         // sh x2, 2(x1)
        write_op(25, 32'h00008203,  4, 32'hFFFFFFF8);   // lb x4, 0(x1)
        write_op(26, 32'h0000C203,  4, 32'h000000F8);   // lbu x4, 0(x1)
        write_op(27, 32'h00209203,  4, 32'hFFFFFFF8);   // lh x4, 2(x1)
        write_op(28, 32'h0020D203,  4, 32'h0000FFF8);   // lhu x4, 2(x1)
        write_op(29, 32'h0000A203,  4, 32'hFFF802F8);   // lw x4, 0(x1)

        // 每个分支都应跳过紧随其后的错误计数指令。
        dut.u_if.u_imem.mem[30] = 32'h00210463;         // beq x2, x2, +8
        dut.u_if.u_imem.mem[31] = 32'h00128293;         // addi x5, x5, 1
        dut.u_if.u_imem.mem[32] = 32'h00311463;         // bne x2, x3, +8
        dut.u_if.u_imem.mem[33] = 32'h00128293;         // addi x5, x5, 1
        dut.u_if.u_imem.mem[34] = 32'h00314463;         // blt x2, x3, +8
        dut.u_if.u_imem.mem[35] = 32'h00128293;         // addi x5, x5, 1
        dut.u_if.u_imem.mem[36] = 32'h0021D463;         // bge x3, x2, +8
        dut.u_if.u_imem.mem[37] = 32'h00128293;         // addi x5, x5, 1
        dut.u_if.u_imem.mem[38] = 32'h0021E463;         // bltu x3, x2, +8
        dut.u_if.u_imem.mem[39] = 32'h00128293;         // addi x5, x5, 1
        dut.u_if.u_imem.mem[40] = 32'h00317463;         // bgeu x2, x3, +8
        dut.u_if.u_imem.mem[41] = 32'h00128293;         // addi x5, x5, 1

        // x6 指向数组，x7 记录剩余元素数，x8 保存累加和。
        dut.u_if.u_imem.mem[42] = 32'h01008313;         // addi x6, x1, 16
        dut.u_if.u_imem.mem[43] = 32'h04000393;         // addi x7, x0, 64
        dut.u_if.u_imem.mem[44] = 32'h80000537;         // lui x10, 0x80000
        dut.u_if.u_imem.mem[45] = 32'h018000EF;         // jal x1, sum
        dut.u_if.u_imem.mem[46] = 32'h00852023;         // sw x8, 0(x10)  LED
        dut.u_if.u_imem.mem[47] = 32'h00552E23;         // sw x5, 28(x10) EXIT
        // EXIT 后插入 NOP，避免尾部自跳转计入程序的重定向次数。
        dut.u_if.u_imem.mem[48] = 32'h00000013;         // nop
        dut.u_if.u_imem.mem[49] = 32'h0000006F;         // jal x0, 0
        dut.u_if.u_imem.mem[51] = 32'h00000413;         // sum: addi x8, x0, 0
        dut.u_if.u_imem.mem[52] = 32'h00032483;         // loop: lw x9, 0(x6)
        dut.u_if.u_imem.mem[53] = 32'h00940433;         // add x8, x8, x9
        dut.u_if.u_imem.mem[54] = 32'h00430313;         // addi x6, x6, 4
        dut.u_if.u_imem.mem[55] = 32'hFFF38393;         // addi x7, x7, -1
        dut.u_if.u_imem.mem[56] = 32'hFE0398E3;         // bne x7, x0, loop
        dut.u_if.u_imem.mem[57] = 32'h00008067;         // jalr x0, 0(x1)

        repeat (3) @(negedge clk);
        rst = 0;
    end

    // 计数截止到写 EXIT 的 Store 到达 WB，包含流水线填充开销。
    always @(posedge clk) begin
        if (rst) begin
            cycles = 0;
            retired = 0;
            stalls = 0;
            redirects = 0;
        end else begin
            cycles = cycles + 1;
            if (dut.stall) stalls = stalls + 1;
            if (dut.redirect && !exit_valid) redirects = redirects + 1;
            if (dut.valid_wb) begin
                retired = retired + 1;
                word_index = (dut.pc_plus4_wb - 4) >> 2;
                if (word_index < 30 && pending[word_index]) begin
                    if ({dut.w_en, dut.wadd, dut.w_da} !==
                        {1'b1, expected_rd[word_index], expected_data[word_index]}) begin
                        $display("FAIL PC=%h write x%0d=%h expected x%0d=%h",
                                 dut.pc_plus4_wb-4, dut.wadd, dut.w_da,
                                 expected_rd[word_index], expected_data[word_index]);
                        $finish;
                    end
                    pending[word_index] = 0;
                end
            end
            if (exit_valid === 1'b1) begin
                for (i = 0; i < 30; i = i + 1) begin
                    if (pending[i]) begin
                        $display("FAIL missing write at PC=%h", 4*i);
                        $finish;
                    end
                end
                check_result(exit_code, 0, "branch errors");
                check_result(dut.u_mem.u_dmem.mem[0], 32'hFFF8_02F8, "store lanes");
                check_result(dut.u_rf.regs[1], 184, "return address");
                check_result(dut.u_rf.regs[6], 32'h0001_0110, "array end");
                check_result(dut.u_rf.regs[7], 0, "remaining elements");
                check_result(dut.u_rf.regs[8], expected_sum, "sum");
                check_result(led, expected_sum, "LED");
                check_result(stalls, 64, "load-use stalls");
                // 6 次条件分支、63 次循环回跳、1 次调用和 1 次返回。
                check_result(redirects, 71, "redirects");
                check_result(retired, 364, "retired instructions");
                $display("PASS tb_cpu_program: sum=%0d cycles=%0d retired=%0d CPI=%0.2f stalls=%0d redirects=%0d",
                         led, cycles, retired, cycles * 1.0 / retired, stalls, redirects);
                $finish;
            end else if (cycles >= 1500) begin
                $display("FAIL timeout at PC=%h", dut.u_if.u_pc.pc);
                $finish;
            end
        end
    end
endmodule
