// MEM + WB 测试
//
// testbench 扮演 EX/MEM 寄存器：每拍送入一条访存指令，下一拍在 WB 输出端检查结果。
// sim/dmem_test.mem 中 0x0001_0000 = DEADBEEF，0x0001_0004 = CAFEF00D。
//
// 运行（在仓库根目录）：
//   iverilog -g2012 -o sim/tb_mem_wb.vvp sim/tb_mem_wb.v rtl/mem/*.v rtl/wb/*.v
//   vvp sim/tb_mem_wb.vvp
`timescale 1ns/1ps

module tb_mem_wb;

    localparam [1:0] W = 2'b00, H = 2'b01, B = 2'b10;
    localparam [1:0] WB_ALU = 2'b00, WB_RAM = 2'b01, WB_PC4 = 2'b10;

    reg clk = 0, rst = 1;
    always #5 clk = ~clk;

    // ---- 扮演 EX/MEM ----
    reg        valid_mem = 0;
    reg [31:0] alu_result_mem = 0, rs2_data_mem = 0, pc_plus4_mem = 0;
    reg [4:0]  rd_mem = 0;
    reg        mem_read_mem = 0, mem_write_mem = 0, load_unsigned_mem = 0, reg_we_mem = 0;
    reg [1:0]  load_type_mem = W, wb_sel_mem = WB_ALU;

    reg [15:0] sw  = 16'h5A5A;
    reg [3:0]  btn = 4'b1010;

    wire        valid_wb, reg_we_wb, load_unsigned_wb, exit_valid;
    wire [31:0] alu_result_wb, pc_plus4_wb, mem_word_wb, exit_code;
    wire [4:0]  rd_wb;
    wire [1:0]  wb_sel_wb, load_type_wb;
    wire [15:0] led, seg_value;

    mem_stage #(.DMEM_INIT_FILE("")) u_mem (
        .clk(clk), .rst(rst),
        .valid_mem(valid_mem), .alu_result_mem(alu_result_mem), .rs2_data_mem(rs2_data_mem),
        .rd_mem(rd_mem), .pc_plus4_mem(pc_plus4_mem),
        .mem_read_mem(mem_read_mem), .mem_write_mem(mem_write_mem),
        .load_type_mem(load_type_mem), .load_unsigned_mem(load_unsigned_mem),
        .wb_sel_mem(wb_sel_mem), .reg_we_mem(reg_we_mem),
        .valid_wb(valid_wb), .alu_result_wb(alu_result_wb), .pc_plus4_wb(pc_plus4_wb),
        .rd_wb(rd_wb), .reg_we_wb(reg_we_wb), .wb_sel_wb(wb_sel_wb),
        .load_type_wb(load_type_wb), .load_unsigned_wb(load_unsigned_wb),
        .mem_word_wb(mem_word_wb),
        .sw(sw), .btn(btn), .led(led), .seg_value(seg_value),
        .exit_valid(exit_valid), .exit_code(exit_code)
    );

    wire        w_en;
    wire [4:0]  wadd;
    wire [31:0] w_da;

    wb u_wb (
        .valid(valid_wb), .mem_word(mem_word_wb), .addr(alu_result_wb),
        .alu_result(alu_result_wb), .pc_plus4(pc_plus4_wb), .rd(rd_wb),
        .load_type(load_type_wb), .load_unsigned(load_unsigned_wb),
        .wb_sel(wb_sel_wb), .reg_we(reg_we_wb),
        .w_en(w_en), .wadd(wadd), .w_da(w_da)
    );

    integer errors = 0;
    integer n_checks = 0;
    reg [31:0] pc = 32'h100;

    // 在下降沿送入一条指令，下一个上升沿之后检查 WB 输出
    task issue(input v, input rd_en, input wr_en, input [1:0] lt, input lu,
               input [1:0] ws, input rwe, input [4:0] rd, input [31:0] a, input [31:0] d);
        begin
            @(negedge clk);
            valid_mem = v; mem_read_mem = rd_en; mem_write_mem = wr_en;
            load_type_mem = lt; load_unsigned_mem = lu; wb_sel_mem = ws; reg_we_mem = rwe;
            rd_mem = rd; alu_result_mem = a; rs2_data_mem = d;
            pc_plus4_mem = pc + 4; pc = pc + 4;
            @(posedge clk); #1;
        end
    endtask

    task expect_wb(input exp_en, input [4:0] exp_rd, input [31:0] exp_da, input [8*24-1:0] name);
        begin
            n_checks = n_checks + 1;
            if (w_en !== exp_en || (exp_en && (wadd !== exp_rd || w_da !== exp_da))) begin
                $display("错误 [%0s]: w_en=%b wadd=%0d w_da=%h，期望 w_en=%b wadd=%0d w_da=%h",
                         name, w_en, wadd, w_da, exp_en, exp_rd, exp_da);
                errors = errors + 1;
            end
        end
    endtask

    // 便捷写法
    task LOAD (input [1:0] lt, input lu, input [4:0] rd, input [31:0] a);
        issue(1, 1, 0, lt, lu, WB_RAM, 1, rd, a, 32'b0);
    endtask
    task STORE(input [1:0] lt, input [31:0] a, input [31:0] d);
        issue(1, 0, 1, lt, 0, WB_ALU, 0, 5'd0, a, d);
    endtask

    reg [31:0] c1, c2;

    integer fixture;
    initial begin
        // 命令行从仓库根目录运行，Vivado 将初始化文件导出到仿真目录。
        fixture = $fopen("sim/dmem_test.mem", "r");
        if (fixture != 0) begin
            $fclose(fixture);
            $readmemh("sim/dmem_test.mem", u_mem.u_dmem.mem);
        end else begin
            $readmemh("dmem_test.mem", u_mem.u_dmem.mem);
        end
    end

    initial begin
        repeat (3) @(negedge clk);
        rst = 0;

        // 1. DMEM 初始化内容
        LOAD(W, 0, 5'd1, 32'h0001_0000);  expect_wb(1, 1, 32'hDEADBEEF, "init word0");
        LOAD(W, 0, 5'd2, 32'h0001_0004);  expect_wb(1, 2, 32'hCAFEF00D, "init word1");

        // 2. SW 后紧接着 LW 同一地址（背靠背）
        STORE(W, 32'h0001_0010, 32'h1122_3344);  expect_wb(0, 0, 0, "sw no regwrite");
        LOAD(W, 0, 5'd3, 32'h0001_0010);         expect_wb(1, 3, 32'h1122_3344, "lw after sw");

        // 3. 字节读：小端，0x44 在最低地址
        LOAD(B, 1, 5'd4, 32'h0001_0010);  expect_wb(1, 4, 32'h0000_0044, "lbu byte0");
        LOAD(B, 1, 5'd5, 32'h0001_0013);  expect_wb(1, 5, 32'h0000_0011, "lbu byte3");
        LOAD(B, 0, 5'd6, 32'h0001_0003);  expect_wb(1, 6, 32'hFFFF_FFDE, "lb sign-ext");
        LOAD(B, 1, 5'd6, 32'h0001_0003);  expect_wb(1, 6, 32'h0000_00DE, "lbu zero-ext");

        // 4. SB 只改一个字节，其余不变
        STORE(B, 32'h0001_0011, 32'hFFFF_FFAB);
        LOAD(W, 0, 5'd7, 32'h0001_0010);  expect_wb(1, 7, 32'h1122_AB44, "sb byte1");

        // 5. SH 写高半字，LH / LHU
        STORE(H, 32'h0001_0012, 32'h0000_8001);
        LOAD(W, 0, 5'd8, 32'h0001_0010);  expect_wb(1, 8, 32'h8001_AB44, "sh upper half");
        LOAD(H, 0, 5'd9, 32'h0001_0012);  expect_wb(1, 9, 32'hFFFF_8001, "lh sign-ext");
        LOAD(H, 1, 5'd9, 32'h0001_0012);  expect_wb(1, 9, 32'h0000_8001, "lhu zero-ext");
        LOAD(H, 0, 5'd9, 32'h0001_0010);  expect_wb(1, 9, 32'hFFFF_AB44, "lh lower half");

        // 6. 被冲刷的 store（valid=0）不能写入；被冲刷的 load 不写寄存器
        issue(0, 0, 1, W, 0, WB_ALU, 0, 5'd0, 32'h0001_0010, 32'h0BAD_0BAD);
        issue(0, 1, 0, W, 0, WB_RAM, 1, 5'd10, 32'h0001_0010, 0);
                                          expect_wb(0, 0, 0, "flushed load");
        LOAD(W, 0, 5'd10, 32'h0001_0010); expect_wb(1, 10, 32'h8001_AB44, "flushed store");

        // 7. 非访存指令：ALU 结果、PC+4 写回
        issue(1, 0, 0, W, 0, WB_ALU, 1, 5'd11, 32'h1234_5678, 0);
                                          expect_wb(1, 11, 32'h1234_5678, "alu result");
        issue(1, 0, 0, W, 0, WB_PC4, 1, 5'd1, 32'h0000_0000, 0);
                                          expect_wb(1, 1, pc, "jal pc+4");

        // 8. 外设：LED、SW、BTN、CYCLE
        STORE(W, 32'h8000_0000, 32'h0000_BEEF);
        if (led !== 16'hBEEF) begin $display("错误: led=%h，期望 BEEF", led); errors = errors + 1; end
        LOAD(W, 0, 5'd12, 32'h8000_0004);  expect_wb(1, 12, 32'h0000_5A5A, "mmio sw");
        LOAD(W, 0, 5'd13, 32'h8000_000C);  expect_wb(1, 13, 32'h0000_000A, "mmio btn");
        LOAD(W, 0, 5'd14, 32'h8000_0018);  c1 = w_da;
        issue(1, 0, 0, W, 0, WB_ALU, 0, 0, 0, 0);
        LOAD(W, 0, 5'd14, 32'h8000_0018);  c2 = w_da;
        if (c2 - c1 !== 32'd2) begin
            $display("错误: CYCLE 两次读数相差 %0d，期望 2", c2 - c1); errors = errors + 1;
        end
        LOAD(W, 0, 5'd15, 32'h8000_0000);  expect_wb(1, 15, 32'h0, "read write-only reg = 0");

        // 9. 未映射地址：读返回 0，写被忽略（应看到两条警告）
        LOAD(W, 0, 5'd16, 32'h0002_0000);  expect_wb(1, 16, 32'h0, "unmapped read");
        STORE(W, 32'h0001_4000, 32'h0BAD_0BAD);    // DMEM 末尾之后
        LOAD(W, 0, 5'd17, 32'h0001_0000);  expect_wb(1, 17, 32'hDEADBEEF, "no alias write");

        // 10. EXIT
        STORE(W, 32'h8000_0008, 32'h0000_1234);
        if (seg_value !== 16'h1234) begin $display("错误: seg=%h", seg_value); errors = errors + 1; end
        if (exit_valid !== 1'b0)    begin $display("错误: 未写 EXIT 时 exit_valid=1"); errors = errors + 1; end
        STORE(W, 32'h8000_001C, 32'h0000_0000);
        if (exit_valid !== 1'b1 || exit_code !== 32'h0) begin
            $display("错误: EXIT 写入后 exit_valid=%b exit_code=%h", exit_valid, exit_code);
            errors = errors + 1;
        end
        if (seg_value !== 16'h0000) begin
            $display("错误: EXIT 后数码管应显示退出码，实际 %h", seg_value); errors = errors + 1;
        end

        // 11. 访问宽度或地址对齐不合法时，不得改写 DMEM 或 MMIO。
        STORE(W, 32'h0001_0011, 32'h0BAD_0BAD);
        STORE(H, 32'h0001_0013, 32'h0000_4444);
        LOAD(W, 0, 5'd18, 32'h0001_0010);
        expect_wb(1, 18, 32'h8001_AB44, "misaligned stores");
        LOAD(W, 0, 5'd19, 32'h0001_0011);
        expect_wb(1, 19, 32'd0, "misaligned lw");
        LOAD(H, 0, 5'd20, 32'h0001_0013);
        expect_wb(1, 20, 32'd0, "misaligned lh");

        STORE(B, 32'h8000_0000, 32'h0000_0022);
        STORE(H, 32'h8000_0000, 32'h0000_3344);
        STORE(W, 32'h8000_0001, 32'h0000_5566);
        if (led !== 16'hBEEF) begin
            $display("错误: 无效 MMIO 写改变了 LED，当前值 %h", led);
            errors = errors + 1;
        end
        LOAD(B, 1, 5'd21, 32'h8000_0004);
        expect_wb(1, 21, 32'd0, "MMIO byte read");
        LOAD(H, 1, 5'd21, 32'h8000_0004);
        expect_wb(1, 21, 32'd0, "MMIO halfword read");
        LOAD(W, 0, 5'd21, 32'h8000_0005);
        expect_wb(1, 21, 32'd0, "MMIO misaligned lw");

        // 12. 复位沿屏蔽仍留在 MEM 的写请求。
        @(negedge clk);
        rst = 1;
        valid_mem = 1;
        mem_read_mem = 0;
        mem_write_mem = 1;
        load_type_mem = W;
        alu_result_mem = 32'h0001_0010;
        rs2_data_mem = 32'h0BAD_0BAD;
        @(posedge clk); #1;
        expect_wb(0, 0, 0, "reset clears WB");
        @(negedge clk);
        rst = 0;
        valid_mem = 0;
        LOAD(W, 0, 5'd22, 32'h0001_0010);
        expect_wb(1, 22, 32'h8001_AB44, "reset blocks store");

        $display("共 %0d 项写回检查", n_checks);
        if (errors == 0) $display("PASS：MEM + WB 全部检查通过");
        else             $display("FAIL：共 %0d 处错误", errors);
        $finish;
    end

endmodule
