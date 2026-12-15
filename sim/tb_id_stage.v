`timescale 1ns/1ps

module tb_id_stage;
    reg clk = 0, rst = 1, flush = 0;
    reg [31:0] instr = 0;
    reg [4:0] wadd = 0;
    reg [31:0] w_da = 0;
    reg w_en = 0;
    reg [5:0] i;  // 计数到 32 后结束遍历，低 5 位为寄存器地址。

    always #5 clk = ~clk;

    wire [31:0] imm, data1, data2;
    wire reg_we, mem_read, mem_write, load_unsigned, branch, jal, jalr;
    wire alu_src_pc, alu_src_imm, illegal, fence, ecall, ebreak;
    wire [3:0] alu_op;
    wire [2:0] branch_type;
    wire [1:0] wb_sel, load_type;

    decoder u_decoder (
        .instr(instr), .reg_we(reg_we), .mem_read(mem_read), .mem_write(mem_write),
        .load_type(load_type), .load_unsigned(load_unsigned), .wb_sel(wb_sel),
        .alu_op(alu_op), .alu_src_pc(alu_src_pc), .alu_src_imm(alu_src_imm),
        .branch(branch), .branch_type(branch_type), .jal(jal), .jalr(jalr),
        .fence(fence), .ecall(ecall), .ebreak(ebreak), .illegal(illegal)
    );

    imm_gen u_imm (.instr(instr), .imm(imm));
    rf u_rf (
        .clk(clk), .rst(rst), .radd1(instr[19:15]), .radd2(instr[24:20]),
        .wadd(wadd), .w_da(w_da), .w_en(w_en), .r_da1(data1), .r_da2(data2)
    );

    wire        valid_ex;
    wire [31:0] pc_ex;
    wire [31:0] pc_plus4_ex;
    wire [31:0] imm_ex;
    wire [31:0] rs1_raw_ex;
    wire [31:0] rs2_raw_ex;
    wire [4:0]  rs1_ex;
    wire [4:0]  rs2_ex;
    wire [4:0]  rd_ex;
    wire        reg_we_ex;
    wire        mem_read_ex;
    wire        mem_write_ex;
    wire [1:0]  load_type_ex;
    wire        load_unsigned_ex;
    wire [1:0]  wb_sel_ex;
    wire [3:0]  alu_op_ex;
    wire        alu_src_pc_ex;
    wire        alu_src_imm_ex;
    wire        branch_ex;
    wire [2:0]  branch_type_ex;
    wire        jal_ex;
    wire        jalr_ex;

    id_ex_reg u_id_ex (
        .clk(clk), .rst(rst), .flush(flush),
        .valid_id(!illegal), .valid_ex(valid_ex),
        .pc_id(32'h120), .pc_ex(pc_ex),
        .pc_plus4_id(32'h124), .pc_plus4_ex(pc_plus4_ex),
        .imm_id(imm), .imm_ex(imm_ex),
        .rs1_raw_id(data1), .rs1_raw_ex(rs1_raw_ex),
        .rs2_raw_id(data2), .rs2_raw_ex(rs2_raw_ex),
        .rs1_id(instr[19:15]), .rs1_ex(rs1_ex),
        .rs2_id(instr[24:20]), .rs2_ex(rs2_ex),
        .rd_id(instr[11:7]), .rd_ex(rd_ex),
        .reg_we_id(reg_we), .reg_we_ex(reg_we_ex),
        .mem_read_id(mem_read), .mem_read_ex(mem_read_ex),
        .mem_write_id(mem_write), .mem_write_ex(mem_write_ex),
        .load_type_id(load_type), .load_type_ex(load_type_ex),
        .load_unsigned_id(load_unsigned), .load_unsigned_ex(load_unsigned_ex),
        .wb_sel_id(wb_sel), .wb_sel_ex(wb_sel_ex),
        .alu_op_id(alu_op), .alu_op_ex(alu_op_ex),
        .alu_src_pc_id(alu_src_pc), .alu_src_pc_ex(alu_src_pc_ex),
        .alu_src_imm_id(alu_src_imm), .alu_src_imm_ex(alu_src_imm_ex),
        .branch_id(branch), .branch_ex(branch_ex),
        .branch_type_id(branch_type), .branch_type_ex(branch_type_ex),
        .jal_id(jal), .jal_ex(jal_ex),
        .jalr_id(jalr), .jalr_ex(jalr_ex)
    );

    // 在采样沿之前保存输入快照，独立检查寄存器传输与冲刷。
    wire [195:0] id_fields = {
        !illegal, 32'h120, 32'h124, imm, data1,
        data2, instr[19:15], instr[24:20], instr[11:7], reg_we,
        mem_read, mem_write, load_type, load_unsigned, wb_sel,
        alu_op, alu_src_pc, alu_src_imm, branch, branch_type,
        jal, jalr
    };
    wire [195:0] ex_fields = {
        valid_ex, pc_ex, pc_plus4_ex, imm_ex, rs1_raw_ex,
        rs2_raw_ex, rs1_ex, rs2_ex, rd_ex, reg_we_ex,
        mem_read_ex, mem_write_ex, load_type_ex, load_unsigned_ex, wb_sel_ex,
        alu_op_ex, alu_src_pc_ex, alu_src_imm_ex, branch_ex, branch_type_ex,
        jal_ex, jalr_ex
    };
    reg [195:0] expected_ex;

    task check_latch;
        begin
            #1;
            expected_ex = (rst || flush) ? 0 : id_fields;
            @(posedge clk);
            #1;
            if (ex_fields !== expected_ex) begin
                $display("FAIL ID/EX instr=%h actual=%h expected=%h", instr, ex_fields, expected_ex);
                $finish;
            end
        end
    endtask

    localparam [3:0] ADD = 0, SUB = 1, AND_OP = 2, OR_OP = 3, XOR_OP = 4,
                     SLL = 5, SRL = 6, SRA = 7, SLT = 8, SLTU = 9, PASS_B = 10;
    localparam [1:0] W = 0, H = 1, B = 2;
    localparam [1:0] WB_ALU = 0, WB_RAM = 1, WB_PC4 = 2;

    // 控制向量依次为寄存器写、读存储器、写存储器、PC 源、立即数源、
    // 条件分支、JAL、JALR。系统指令按 {illegal, fence, ecall, ebreak} 检查。
    localparam [7:0] REG_OP = 8'b10000000, IMM_OP = 8'b10001000,
                     LOAD = 8'b11001000, STORE = 8'b00101000,
                     BRANCH = 8'b00000100, JAL = 8'b10000010,
                     JALR = 8'b10001001, AUIPC = 8'b10011000;

    task decode(input [31:0] word, input [31:0] exp_imm, input [7:0] ctrl,
                input [3:0] op, input [1:0] wb, input [1:0] width,
                input unsigned_load, input [3:0] sys);
        reg [7:0] actual;
        begin
            @(negedge clk);
            instr = word;
            #1;
            actual = {reg_we, mem_read, mem_write, alu_src_pc, alu_src_imm, branch, jal, jalr};
            if (actual !== ctrl || imm !== exp_imm || alu_op !== op || wb_sel !== wb ||
                load_type !== width || load_unsigned !== unsigned_load ||
                (ctrl == BRANCH && branch_type !== word[14:12]) ||
                {illegal, fence, ecall, ebreak} !== sys) begin
                $display("FAIL ID instr=%h ctrl=%b imm=%h op=%d wb=%b width=%b unsigned=%b sys=%b",
                         instr, actual, imm, alu_op, wb_sel, load_type, load_unsigned,
                         {illegal, fence, ecall, ebreak});
                $finish;
            end
            check_latch;
        end
    endtask

    initial begin
        check_latch;
        @(negedge clk);
        rst = 0;
        // 同一周期读写相同地址时，两路读端口均应取得旁路数据。
        for (i = 6'd0; i < 6'd32; i = i + 6'd1) begin
            @(negedge clk);
            instr = {7'd0, i[4:0], i[4:0], 3'b000, 5'd3, 7'h33};
            w_en = 1;
            wadd = i[4:0];
            w_da = 32'h1000 + i;
            #1;
            if (data1 !== (i ? w_da : 0) || data2 !== (i ? w_da : 0)) begin
                $display("FAIL RF bypass x%0d", i);
                $finish;
            end
            check_latch;
        end
        for (i = 6'd0; i < 6'd32; i = i + 6'd1) begin
            @(negedge clk);
            w_en = 0;
            instr = {7'd0, ~i[4:0], i[4:0], 3'b000, 5'd3, 7'h33};
            #1;
            if (data1 !== (i ? 32'h1000+i : 0) ||
                data2 !== (i == 31 ? 0 : 32'h101F-i)) begin
                $display("FAIL RF read x%0d / x%0d", i, 31-i);
                $finish;
            end
        end

        // 指令字、立即数、控制向量、ALU 操作、写回源、宽度、无符号扩展、系统标志。
        decode(32'h002081B3, 0, REG_OP, ADD, WB_ALU, W, 0, 4'b0000);         // ADD
        decode(32'h002091B3, 0, REG_OP, SLL, WB_ALU, W, 0, 4'b0000);         // SLL
        decode(32'h0020A1B3, 0, REG_OP, SLT, WB_ALU, W, 0, 4'b0000);         // SLT
        decode(32'h0020B1B3, 0, REG_OP, SLTU, WB_ALU, W, 0, 4'b0000);        // SLTU
        decode(32'h0020C1B3, 0, REG_OP, XOR_OP, WB_ALU, W, 0, 4'b0000);      // XOR
        decode(32'h0020D1B3, 0, REG_OP, SRL, WB_ALU, W, 0, 4'b0000);         // SRL
        decode(32'h0020E1B3, 0, REG_OP, OR_OP, WB_ALU, W, 0, 4'b0000);       // OR
        decode(32'h0020F1B3, 0, REG_OP, AND_OP, WB_ALU, W, 0, 4'b0000);      // AND
        decode(32'h402081B3, 0, REG_OP, SUB, WB_ALU, W, 0, 4'b0000);         // SUB
        decode(32'h4020D1B3, 0, REG_OP, SRA, WB_ALU, W, 0, 4'b0000);         // SRA
        decode(32'h80008193, -2048, IMM_OP, ADD, WB_ALU, W, 0, 4'b0000);     // ADDI
        decode(32'h01F09193, 31, IMM_OP, SLL, WB_ALU, W, 0, 4'b0000);        // SLLI
        decode(32'h7FF0A193, 2047, IMM_OP, SLT, WB_ALU, W, 0, 4'b0000);      // SLTI
        decode(32'h7FF0B193, 2047, IMM_OP, SLTU, WB_ALU, W, 0, 4'b0000);     // SLTUI
        decode(32'h7FF0C193, 2047, IMM_OP, XOR_OP, WB_ALU, W, 0, 4'b0000);   // XORI
        decode(32'h01F0D193, 31, IMM_OP, SRL, WB_ALU, W, 0, 4'b0000);        // SRLI
        decode(32'h7FF0E193, 2047, IMM_OP, OR_OP, WB_ALU, W, 0, 4'b0000);    // ORI
        decode(32'h7FF0F193, 2047, IMM_OP, AND_OP, WB_ALU, W, 0, 4'b0000);   // ANDI
        decode(32'h41F0D193, 1055, IMM_OP, SRA, WB_ALU, W, 0, 4'b0000);      // SRAI
        decode(32'hFFC08183, -4, LOAD, ADD, WB_RAM, B, 0, 4'b0000);          // LB
        decode(32'hFFC09183, -4, LOAD, ADD, WB_RAM, H, 0, 4'b0000);          // LH
        decode(32'hFFC0A183, -4, LOAD, ADD, WB_RAM, W, 0, 4'b0000);          // LW
        decode(32'hFFC0C183, -4, LOAD, ADD, WB_RAM, B, 1, 4'b0000);          // LBU
        decode(32'hFFC0D183, -4, LOAD, ADD, WB_RAM, H, 1, 4'b0000);          // LHU
        decode(32'hFE208E23, -4, STORE, ADD, WB_ALU, B, 0, 4'b0000);         // SB
        decode(32'hFE209E23, -4, STORE, ADD, WB_ALU, H, 0, 4'b0000);         // SH
        decode(32'hFE20AE23, -4, STORE, ADD, WB_ALU, W, 0, 4'b0000);         // SW
        decode(32'hFE208EE3, -4, BRANCH, ADD, WB_ALU, W, 0, 4'b0000);        // BEQ
        decode(32'hFE209EE3, -4, BRANCH, ADD, WB_ALU, W, 0, 4'b0000);        // BNE
        decode(32'hFE20CEE3, -4, BRANCH, ADD, WB_ALU, W, 0, 4'b0000);        // BLT
        decode(32'hFE20DEE3, -4, BRANCH, ADD, WB_ALU, W, 0, 4'b0000);        // BGE
        decode(32'hFE20EEE3, -4, BRANCH, ADD, WB_ALU, W, 0, 4'b0000);        // BLTU
        decode(32'hFE20FEE3, -4, BRANCH, ADD, WB_ALU, W, 0, 4'b0000);        // BGEU

        decode(32'h800000EF, -1048576, JAL, ADD, WB_PC4, W, 0, 0);
        decode(32'h7FFFF0EF, 1048574, JAL, ADD, WB_PC4, W, 0, 0);
        decode(32'hFFC080E7, -4, JALR, ADD, WB_PC4, W, 0, 0);
        decode(32'h800001B7, 32'h80000000, IMM_OP, PASS_B, WB_ALU, W, 0, 0);
        decode(32'h12345197, 32'h12345000, AUIPC, ADD, WB_ALU, W, 0, 0);
        decode(32'h80000063, -4096, BRANCH, ADD, WB_ALU, W, 0, 0);
        decode(32'h7E000FE3, 4094, BRANCH, ADD, WB_ALU, W, 0, 0);
        decode(32'h0000000F, 0, 0, ADD, WB_ALU, W, 0, 4'b0100);  // FENCE
        decode(32'h00000073, 0, 0, ADD, WB_ALU, W, 0, 4'b0010);  // ECALL
        decode(32'h00100073, 0, 0, ADD, WB_ALU, W, 0, 4'b0001);  // EBREAK
        decode(32'hFFFFFFFF, 0, 0, ADD, WB_ALU, W, 0, 4'b1000);
        decode(32'h02001013, 32, 0, ADD, WB_ALU, W, 0, 4'b1000); // 非法 SLLI

        @(negedge clk);
        instr = 32'h0020A023;
        flush = 1;
        check_latch;
        flush = 0;
        decode(32'h002081B3, 0, REG_OP, ADD, WB_ALU, W, 0, 0);
        @(negedge clk);
        rst = 1;
        check_latch;
        if ({data1, data2} !== 64'd0) begin
            $display("FAIL RF reset");
            $finish;
        end
        $display("PASS tb_id_stage");
        $finish;
    end
endmodule
