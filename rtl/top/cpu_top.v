// RV32I 五级流水线 CPU 核
module cpu_top #(
    parameter [31:0] RESET_PC        = 32'h0000_0000,
    parameter        IMEM_DEPTH      = 4096,
    parameter        IMEM_INIT_FILE  = "imem.mem",
    parameter        DMEM_DEPTH      = 4096,
    parameter        DMEM_INIT_FILE  = "dmem.mem"
) (
    input  wire        clk,
    input  wire        rst,
    input  wire [15:0] sw,
    input  wire [3:0]  btn,
    output wire [15:0] led,
    output wire [15:0] seg_value,
    output wire        exit_valid,
    output wire [31:0] exit_code
);

    wire stall, flush_id_ex, redirect;
    wire [31:0] redirect_target, pc_id, pc_plus4_id, instr_id;
    wire valid_id;
    wire [6:0] opcode_id = instr_id[6:0];
    wire [4:0] rs1_id = instr_id[19:15];
    wire [4:0] rs2_id = instr_id[24:20];
    wire [4:0] rd_id  = instr_id[11:7];
    wire uses_rs2_id = (opcode_id == 7'b0110011) || (opcode_id == 7'b0100011) ||
                       (opcode_id == 7'b1100011);
    wire uses_rs1_id = uses_rs2_id || (opcode_id == 7'b0010011) ||
                       (opcode_id == 7'b0000011) || (opcode_id == 7'b1100111);

    wire reg_we_id, mem_read_id, mem_write_id, load_unsigned_id, illegal_id;
    wire alu_src_pc_id, alu_src_imm_id, branch_id, jal_id, jalr_id;
    wire [3:0] alu_op_id;
    wire [2:0] branch_type_id;
    wire [1:0] load_type_id, wb_sel_id;
    wire [31:0] rs1_raw_id, rs2_raw_id, imm_id;
    wire issue_valid_id = valid_id && !illegal_id;

    wire valid_ex;
    wire [31:0] pc_ex, pc_plus4_ex, imm_ex, rs1_raw_ex, rs2_raw_ex;
    wire [4:0] rs1_ex, rs2_ex, rd_ex;
    wire reg_we_ex, mem_read_ex, mem_write_ex, load_unsigned_ex;
    wire alu_src_pc_ex, alu_src_imm_ex, branch_ex, jal_ex, jalr_ex;
    wire [3:0] alu_op_ex;
    wire [2:0] branch_type_ex;
    wire [1:0] load_type_ex, wb_sel_ex;
    wire [31:0] rs1_data_ex, rs2_data_ex, alu_result_ex;

    wire valid_mem, mem_read_mem, mem_write_mem, load_unsigned_mem, reg_we_mem;
    wire [31:0] alu_result_mem, rs2_data_mem, pc_plus4_mem;
    wire [4:0] rd_mem;
    wire [1:0] load_type_mem, wb_sel_mem;

    wire valid_wb, reg_we_wb, load_unsigned_wb, w_en;
    wire [31:0] alu_result_wb, pc_plus4_wb, mem_word_wb, w_da;
    wire [4:0] rd_wb, wadd;
    wire [1:0] load_type_wb, wb_sel_wb;

    if_stage #(
        .RESET_PC(RESET_PC), .IMEM_DEPTH(IMEM_DEPTH), .IMEM_INIT_FILE(IMEM_INIT_FILE)
    ) u_if (
        .clk(clk), .rst(rst), .stall(stall), .redirect(redirect),
        .redirect_target(redirect_target), .pc_id(pc_id), .pc_plus4_id(pc_plus4_id),
        .instr_id(instr_id), .valid_id(valid_id)
    );

    decoder u_decoder (
        .instr(instr_id), .reg_we(reg_we_id), .alu_src_imm(alu_src_imm_id),
        .alu_op(alu_op_id), .mem_write(mem_write_id), .mem_read(mem_read_id),
        .load_type(load_type_id), .load_unsigned(load_unsigned_id), .wb_sel(wb_sel_id),
        .branch(branch_id), .branch_type(branch_type_id), .jal(jal_id), .jalr(jalr_id),
        .alu_src_pc(alu_src_pc_id), .illegal(illegal_id)
    );

    imm_gen u_imm (.instr(instr_id), .imm(imm_id));

    rf u_rf (
        .clk(clk), .rst(rst), .radd1(rs1_id), .radd2(rs2_id),
        .wadd(wadd), .w_da(w_da), .w_en(w_en),
        .r_da1(rs1_raw_id), .r_da2(rs2_raw_id)
    );

    ex_hazard_unit u_hazard (
        .valid_id(issue_valid_id), .rs1_id(rs1_id), .rs2_id(rs2_id),
        .uses_rs1_id(uses_rs1_id), .uses_rs2_id(uses_rs2_id),
        .valid_ex(valid_ex), .mem_read_ex(mem_read_ex), .rd_ex(rd_ex),
        .redirect(redirect), .stall(stall), .flush_id_ex(flush_id_ex)
    );

    id_ex_reg u_id_ex (
        .clk               (clk),
        .rst               (rst),
        .flush             (flush_id_ex),
        .valid_id          (issue_valid_id),
        .pc_id             (pc_id),
        .pc_plus4_id       (pc_plus4_id),
        .imm_id            (imm_id),
        .rs1_raw_id        (rs1_raw_id),
        .rs2_raw_id        (rs2_raw_id),
        .rs1_id            (rs1_id),
        .rs2_id            (rs2_id),
        .rd_id             (rd_id),
        .reg_we_id         (reg_we_id),
        .mem_read_id       (mem_read_id),
        .mem_write_id      (mem_write_id),
        .load_type_id      (load_type_id),
        .load_unsigned_id  (load_unsigned_id),
        .wb_sel_id         (wb_sel_id),
        .alu_op_id         (alu_op_id),
        .alu_src_pc_id     (alu_src_pc_id),
        .alu_src_imm_id    (alu_src_imm_id),
        .branch_id         (branch_id),
        .branch_type_id    (branch_type_id),
        .jal_id            (jal_id),
        .jalr_id           (jalr_id),
        .valid_ex          (valid_ex),
        .pc_ex             (pc_ex),
        .pc_plus4_ex       (pc_plus4_ex),
        .imm_ex            (imm_ex),
        .rs1_raw_ex        (rs1_raw_ex),
        .rs2_raw_ex        (rs2_raw_ex),
        .rs1_ex            (rs1_ex),
        .rs2_ex            (rs2_ex),
        .rd_ex             (rd_ex),
        .reg_we_ex         (reg_we_ex),
        .mem_read_ex       (mem_read_ex),
        .mem_write_ex      (mem_write_ex),
        .load_type_ex      (load_type_ex),
        .load_unsigned_ex  (load_unsigned_ex),
        .wb_sel_ex         (wb_sel_ex),
        .alu_op_ex         (alu_op_ex),
        .alu_src_pc_ex     (alu_src_pc_ex),
        .alu_src_imm_ex    (alu_src_imm_ex),
        .branch_ex         (branch_ex),
        .branch_type_ex    (branch_type_ex),
        .jal_ex            (jal_ex),
        .jalr_ex           (jalr_ex)
    );

    ex_forward_unit u_forward (
        .rs1_ex(rs1_ex), .rs2_ex(rs2_ex),
        .rs1_raw_ex(rs1_raw_ex), .rs2_raw_ex(rs2_raw_ex),
        .valid_mem(valid_mem), .reg_we_mem(reg_we_mem), .rd_mem(rd_mem),
        .wb_sel_mem(wb_sel_mem), .alu_result_mem(alu_result_mem), .pc_plus4_mem(pc_plus4_mem),
        .w_en(w_en), .wadd(wadd), .w_da(w_da),
        .rs1_data_ex(rs1_data_ex), .rs2_data_ex(rs2_data_ex)
    );

    ex_stage u_ex (
        .valid_ex(valid_ex), .pc_ex(pc_ex), .rs1_data_ex(rs1_data_ex), .rs2_data_ex(rs2_data_ex),
        .imm_ex(imm_ex), .alu_op_ex(alu_op_ex), .alu_src_pc_ex(alu_src_pc_ex),
        .alu_src_imm_ex(alu_src_imm_ex), .branch_ex(branch_ex), .branch_type_ex(branch_type_ex),
        .jal_ex(jal_ex), .jalr_ex(jalr_ex), .alu_result_ex(alu_result_ex),
        .redirect(redirect), .redirect_target(redirect_target)
    );

    ex_mem_reg u_ex_mem (
        .clk(clk), .rst(rst), .valid_ex(valid_ex), .alu_result_ex(alu_result_ex),
        .rs2_data_ex(rs2_data_ex), .rd_ex(rd_ex), .pc_plus4_ex(pc_plus4_ex),
        .mem_read_ex(mem_read_ex), .mem_write_ex(mem_write_ex), .load_type_ex(load_type_ex),
        .load_unsigned_ex(load_unsigned_ex), .wb_sel_ex(wb_sel_ex), .reg_we_ex(reg_we_ex),
        .valid_mem(valid_mem), .alu_result_mem(alu_result_mem),
        .rs2_data_mem(rs2_data_mem), .rd_mem(rd_mem), .pc_plus4_mem(pc_plus4_mem),
        .mem_read_mem(mem_read_mem), .mem_write_mem(mem_write_mem), .load_type_mem(load_type_mem),
        .load_unsigned_mem(load_unsigned_mem), .wb_sel_mem(wb_sel_mem), .reg_we_mem(reg_we_mem)
    );

    mem_stage #(
        .DMEM_DEPTH(DMEM_DEPTH), .DMEM_INIT_FILE(DMEM_INIT_FILE)
    ) u_mem (
        .clk(clk), .rst(rst), .valid_mem(valid_mem), .alu_result_mem(alu_result_mem),
        .rs2_data_mem(rs2_data_mem), .rd_mem(rd_mem), .pc_plus4_mem(pc_plus4_mem),
        .mem_read_mem(mem_read_mem), .mem_write_mem(mem_write_mem), .load_type_mem(load_type_mem),
        .load_unsigned_mem(load_unsigned_mem), .wb_sel_mem(wb_sel_mem), .reg_we_mem(reg_we_mem),
        .valid_wb(valid_wb), .alu_result_wb(alu_result_wb), .pc_plus4_wb(pc_plus4_wb),
        .rd_wb(rd_wb), .reg_we_wb(reg_we_wb), .wb_sel_wb(wb_sel_wb),
        .load_type_wb(load_type_wb), .load_unsigned_wb(load_unsigned_wb), .mem_word_wb(mem_word_wb),
        .sw(sw), .btn(btn), .led(led), .seg_value(seg_value),
        .exit_valid(exit_valid), .exit_code(exit_code)
    );

    wb u_wb (
        .valid(valid_wb), .mem_word(mem_word_wb), .addr(alu_result_wb), .alu_result(alu_result_wb),
        .pc_plus4(pc_plus4_wb), .rd(rd_wb), .load_type(load_type_wb),
        .load_unsigned(load_unsigned_wb), .wb_sel(wb_sel_wb), .reg_we(reg_we_wb),
        .w_en(w_en), .wadd(wadd), .w_da(w_da)
    );

endmodule
