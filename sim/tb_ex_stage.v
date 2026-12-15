`timescale 1ns/1ps

module tb_ex_stage;

    localparam [3:0] ALU_ADD = 0, SUB = 1, AND_OP = 2, OR_OP = 3, XOR_OP = 4,
                     SLL = 5, SRL = 6, SRA = 7, SLT = 8, SLTU = 9, PASS_B = 10;
    localparam [2:0] BLT = 3'b100, BGE = 3'b101, BLTU = 3'b110, BGEU = 3'b111;
    localparam [2:0] BEQ = 3'b000, BNE = 3'b001;

    reg         valid_ex = 1'b1;
    reg  [31:0] pc_ex = 32'h0000_0100;
    reg  [31:0] rs1_data_ex = 32'd7;
    reg  [31:0] rs2_data_ex = 32'd5;
    reg  [31:0] imm_ex = 32'd0;
    reg  [3:0]  alu_op_ex = ALU_ADD;
    reg         alu_src_pc_ex = 1'b0;
    reg         alu_src_imm_ex = 1'b0;
    reg         branch_ex = 1'b0;
    reg  [2:0]  branch_type_ex = BEQ;
    reg         jal_ex = 1'b0;
    reg         jalr_ex = 1'b0;

    wire [31:0] alu_result_ex;
    wire        redirect;
    wire [31:0] redirect_target;

    integer errors = 0;

    ex_stage dut (
        .valid_ex        (valid_ex),
        .pc_ex           (pc_ex),
        .rs1_data_ex     (rs1_data_ex),
        .rs2_data_ex     (rs2_data_ex),
        .imm_ex          (imm_ex),
        .alu_op_ex       (alu_op_ex),
        .alu_src_pc_ex   (alu_src_pc_ex),
        .alu_src_imm_ex  (alu_src_imm_ex),
        .branch_ex       (branch_ex),
        .branch_type_ex  (branch_type_ex),
        .jal_ex          (jal_ex),
        .jalr_ex         (jalr_ex),
        .alu_result_ex   (alu_result_ex),
        .redirect        (redirect),
        .redirect_target (redirect_target)
    );

    task check_alu(input [31:0] expected, input [8*24-1:0] name);
        begin
            #1;
            if ((alu_result_ex !== expected) || (redirect !== 1'b0)) begin
                $display("FAIL [%0s]: alu=%h expected=%h redirect=%b",
                         name, alu_result_ex, expected, redirect);
                errors = errors + 1;
            end
        end
    endtask

    task check_redirect(
        input            expected_request,
        input [31:0]     expected_target,
        input [8*24-1:0] name
    );
        begin
            #1;
            // 仅在请求跳转时检查目标地址
            if ((redirect !== expected_request) ||
                (expected_request && (redirect_target !== expected_target))) begin
                $display("FAIL [%0s]: redirect=%b expected=%b target=%h expected=%h",
                         name, redirect, expected_request, redirect_target, expected_target);
                errors = errors + 1;
            end
        end
    endtask


    task check_op(input [3:0] op, input [31:0] a, input [31:0] b,
                  input [31:0] expected, input [8*24-1:0] name);
        begin
            alu_op_ex = op;
            rs1_data_ex = a;
            rs2_data_ex = b;
            check_alu(expected, name);
        end
    endtask

    task check_branch(input [2:0] kind, input [31:0] a, input [31:0] b,
                      input taken, input [8*24-1:0] name);
        begin
            branch_type_ex = kind;
            rs1_data_ex = a;
            rs2_data_ex = b;
            check_redirect(taken, 32'hF0, name);
        end
    endtask

    // 字段顺序：valid、地址或结果、Store 数据、rd、PC+4、读、写、访存宽度、扩展方式、写回选择、写回使能
    localparam [109:0] STORE_DATA = {
        1'b1, 32'h0001_0010, 32'hA5A5_5A5A, 5'd0, 32'h0000_0104,
        1'b0, 1'b1, 2'b01, 1'b0, 2'b00, 1'b0
    };
    localparam [109:0] LOAD_DATA = {
        1'b1, 32'h0001_0013, 32'h1234_5678, 5'd9, 32'h0000_0108,
        1'b1, 1'b0, 2'b10, 1'b1, 2'b01, 1'b1
    };
    localparam [109:0] BUBBLE_DATA = {1'b0, LOAD_DATA[108:0]};
    localparam [109:0] JAL_DATA = {
        1'b1, 32'd0, 32'd0, 5'd1, 32'h0000_0110,
        1'b0, 1'b0, 2'b00, 1'b0, 2'b10, 1'b1
    };

    reg clk = 0, rst = 1;
    reg mem_read_ex = 0, mem_write_ex = 0, reg_we_ex = 0, load_unsigned_ex = 0;
    reg [1:0] load_type_ex = 0, wb_sel_ex = 0;
    reg [4:0] rd_ex = 0;
    wire [31:0] pc_plus4_ex = pc_ex + 32'd4;
    wire [109:0] mem_data;

    always #5 clk = ~clk;

    wire        valid_mem;
    wire [31:0] alu_result_mem;
    wire [31:0] rs2_data_mem;
    wire [4:0]  rd_mem;
    wire [31:0] pc_plus4_mem;
    wire        mem_read_mem;
    wire        mem_write_mem;
    wire [1:0]  load_type_mem;
    wire        load_unsigned_mem;
    wire [1:0]  wb_sel_mem;
    wire        reg_we_mem;

    assign mem_data = {valid_mem, alu_result_mem, rs2_data_mem, rd_mem, pc_plus4_mem,
                       mem_read_mem, mem_write_mem, load_type_mem, load_unsigned_mem,
                       wb_sel_mem, reg_we_mem};

    ex_mem_reg u_ex_mem (
        .clk               (clk),
        .rst               (rst),
        .valid_ex          (valid_ex),
        .alu_result_ex     (alu_result_ex),
        .rs2_data_ex       (rs2_data_ex),
        .rd_ex             (rd_ex),
        .pc_plus4_ex       (pc_plus4_ex),
        .mem_read_ex       (mem_read_ex),
        .mem_write_ex      (mem_write_ex),
        .load_type_ex      (load_type_ex),
        .load_unsigned_ex  (load_unsigned_ex),
        .wb_sel_ex         (wb_sel_ex),
        .reg_we_ex         (reg_we_ex),
        .valid_mem         (valid_mem),
        .alu_result_mem    (alu_result_mem),
        .rs2_data_mem      (rs2_data_mem),
        .rd_mem            (rd_mem),
        .pc_plus4_mem      (pc_plus4_mem),
        .mem_read_mem      (mem_read_mem),
        .mem_write_mem     (mem_write_mem),
        .load_type_mem     (load_type_mem),
        .load_unsigned_mem (load_unsigned_mem),
        .wb_sel_mem        (wb_sel_mem),
        .reg_we_mem        (reg_we_mem)
    );

    task check_mem(input [109:0] expected, input [8*24-1:0] name);
        begin
            #1;
            if (mem_data !== expected) begin
                $display("FAIL [%0s]: mem=%h expected=%h", name, mem_data, expected);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        check_op(ALU_ADD, 32'hFFFF_FFFF, 1, 0, "ADD wrap");
        check_op(ALU_ADD, 32'h7FFF_FFFF, 1, 32'h8000_0000, "ADD signed limit");
        check_op(SUB, 1, 2, 32'hFFFF_FFFF, "SUB borrow");
        check_op(AND_OP, 32'hFF00_FF00, 32'h0FF0_0FF0, 32'h0F00_0F00, "AND");
        check_op(OR_OP,  32'hFF00_FF00, 32'h0FF0_0FF0, 32'hFFF0_FFF0, "OR");
        check_op(XOR_OP, 32'hFF00_FF00, 32'h0FF0_0FF0, 32'hF0F0_F0F0, "XOR");
        check_op(SLL, 1, 33, 2, "SLL shift mask");
        check_op(SRL, 32'h8000_0000, 31, 1, "SRL");
        check_op(SRA, 32'h8000_0000, 31, 32'hFFFF_FFFF, "SRA");
        check_op(SLT, -1, 1, 1, "SLT");
        check_op(SLTU, -1, 1, 0, "SLTU");
        check_op(SLT, 1, -1, 0, "SLT reverse");
        check_op(SLTU, 1, -1, 1, "SLTU reverse");
        check_op(PASS_B, 5, 32'h1234_5000, 32'h1234_5000, "LUI");
        check_op(ALU_ADD, 7, 5, 12, "ADD");

        alu_src_imm_ex = 1;
        imm_ex = 9;
        check_alu(16, "ADDI");
        alu_src_pc_ex = 1;
        imm_ex = 32'h2000;
        check_alu(32'h2100, "AUIPC");

        // 相同的位模式在有符号和无符号比较下大小关系相反。
        alu_src_pc_ex = 0;
        alu_src_imm_ex = 0;
        branch_ex = 1;
        imm_ex = -16;
        check_branch(BEQ,  7, 7, 1, "BEQ taken");
        check_branch(BEQ,  7, 8, 0, "BEQ fall through");
        check_branch(BNE,  7, 8, 1, "BNE taken");
        check_branch(BNE,  7, 7, 0, "BNE equal");
        check_branch(BLT, 32'h8000_0000, 32'h7FFF_FFFF, 1, "BLT signed");
        check_branch(BLT,  1, 1, 0, "BLT equal");
        check_branch(BGE,  1, 1, 1, "BGE equal");
        check_branch(BGE, -1, 1, 0, "BGE negative");
        check_branch(BLTU, 1, -1, 1, "BLTU taken");
        check_branch(BLTU, -1, 1, 0, "BLTU unsigned");
        check_branch(BGEU, -1, 1, 1, "BGEU unsigned");
        check_branch(BGEU, 1, -1, 0, "BGEU fall through");
        check_branch(BGEU, 0, 0, 1, "BGEU equal");

        branch_ex = 0;
        jal_ex = 1;
        imm_ex = 32'h20;
        check_redirect(1, 32'h120, "JAL");
        jal_ex = 0;
        jalr_ex = 1;
        alu_src_imm_ex = 1;
        rs1_data_ex = 32'h201;
        imm_ex = 4;
        check_redirect(1, 32'h204, "JALR clear bit 0");
        valid_ex = 0;
        check_redirect(0, 0, "invalid JALR");
        jalr_ex = 0;
        jal_ex = 1;
        check_redirect(0, 0, "invalid JAL");
        jal_ex = 0;
        branch_ex = 1;
        check_branch(BEQ, 1, 1, 0, "invalid BEQ");

        // EX/MEM 将访存地址与写数据分别锁存。
        @(posedge clk);
        check_mem(0, "reset");
        @(negedge clk);
        rst = 0;
        valid_ex = 1;
        branch_ex = 0;
        rs1_data_ex = 32'h0001_0000;
        rs2_data_ex = 32'hA5A5_5A5A;
        imm_ex = 16;
        mem_write_ex = 1;
        load_type_ex = 2'b01;
        @(posedge clk);
        check_mem(STORE_DATA, "store");
        @(negedge clk);
        pc_ex = 32'h104;
        rs2_data_ex = 32'h1234_5678;
        imm_ex = 19;
        mem_write_ex = 0;
        mem_read_ex = 1;
        rd_ex = 9;
        reg_we_ex = 1;
        load_type_ex = 2'b10;
        load_unsigned_ex = 1;
        wb_sel_ex = 2'b01;
        check_mem(STORE_DATA, "hold until posedge");
        @(posedge clk);
        check_mem(LOAD_DATA, "load");
        @(negedge clk);
        valid_ex = 0;
        @(posedge clk);
        check_mem(BUBBLE_DATA, "bubble");
        @(negedge clk);
        valid_ex = 1;
        pc_ex = 32'h10C;
        jal_ex = 1;
        alu_src_imm_ex = 0;
        rs1_data_ex = 0;
        rs2_data_ex = 0;
        rd_ex = 1;
        mem_read_ex = 0;
        load_type_ex = 0;
        load_unsigned_ex = 0;
        wb_sel_ex = 2'b10;
        @(posedge clk);
        check_mem(JAL_DATA, "JAL after bubble");

        if (errors == 0) $display("PASS tb_ex_stage");
        else             $display("FAIL tb_ex_stage: %0d errors", errors);
        $finish;
    end
endmodule
