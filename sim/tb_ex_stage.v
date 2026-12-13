`timescale 1ns/1ps

module tb_ex_stage;

    localparam [3:0] ALU_ADD = 4'd0;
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

    initial begin
        // ALU 分别使用寄存器数据、立即数和当前 PC
        check_alu(32'd12, "ADD");

        alu_src_imm_ex = 1'b1;
        imm_ex = 32'd9;
        check_alu(32'd16, "ADDI");

        alu_src_pc_ex = 1'b1;
        imm_ex = 32'h0000_2000;
        check_alu(32'h0000_2100, "AUIPC");

        alu_src_pc_ex = 1'b0;
        alu_src_imm_ex = 1'b0;
        branch_ex = 1'b1;
        rs2_data_ex = 32'd7;
        imm_ex = 32'h0000_0014;
        check_redirect(1'b1, 32'h0000_0114, "BEQ taken");

        rs2_data_ex = 32'd8;
        check_redirect(1'b0, 32'd0, "BEQ not taken");

        branch_type_ex = BNE;
        imm_ex = 32'hFFFF_FFF0;
        check_redirect(1'b1, 32'h0000_00F0, "BNE backward");

        branch_ex = 1'b0;
        jal_ex = 1'b1;
        imm_ex = 32'h0000_0020;
        check_redirect(1'b1, 32'h0000_0120, "JAL");

        jal_ex = 1'b0;
        jalr_ex = 1'b1;
        alu_src_imm_ex = 1'b1;
        rs1_data_ex = 32'h0000_0201;
        imm_ex = 32'd4;
        check_redirect(1'b1, 32'h0000_0204, "JALR clear bit 0");

        // valid_ex 为 0 时，三种跳转均不得发出请求
        valid_ex = 1'b0;
        check_redirect(1'b0, 32'd0, "invalid JALR");

        jalr_ex = 1'b0;
        jal_ex = 1'b1;
        check_redirect(1'b0, 32'd0, "invalid JAL");

        jal_ex = 1'b0;
        branch_ex = 1'b1;
        branch_type_ex = BEQ;
        rs2_data_ex = rs1_data_ex;
        check_redirect(1'b0, 32'd0, "invalid BEQ");

        if (errors == 0) $display("PASS: EX stage tests passed");
        else             $display("FAIL: %0d EX stage test(s) failed", errors);
        $finish;
    end

endmodule