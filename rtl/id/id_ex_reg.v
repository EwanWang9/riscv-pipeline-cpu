// ID/EX 流水线寄存器：将操作数与控制信号同步送入 EX
module id_ex_reg (
    input  wire       clk,
    input  wire       rst,
    input  wire       flush,
    input  wire       valid_id,
    input  wire [31:0] pc_id,
    input  wire [31:0] pc_plus4_id,
    input  wire [31:0] imm_id,
    input  wire [31:0] rs1_raw_id,
    input  wire [31:0] rs2_raw_id,
    input  wire [4:0] rs1_id,
    input  wire [4:0] rs2_id,
    input  wire [4:0] rd_id,
    input  wire       reg_we_id,
    input  wire       mem_read_id,
    input  wire       mem_write_id,
    input  wire [1:0] load_type_id,
    input  wire       load_unsigned_id,
    input  wire [1:0] wb_sel_id,
    input  wire [3:0] alu_op_id,
    input  wire       alu_src_pc_id,
    input  wire       alu_src_imm_id,
    input  wire       branch_id,
    input  wire [2:0] branch_type_id,
    input  wire       jal_id,
    input  wire       jalr_id,

    output reg        valid_ex,
    output reg  [31:0] pc_ex,
    output reg  [31:0] pc_plus4_ex,
    output reg  [31:0] imm_ex,
    output reg  [31:0] rs1_raw_ex,
    output reg  [31:0] rs2_raw_ex,
    output reg  [4:0] rs1_ex,
    output reg  [4:0] rs2_ex,
    output reg  [4:0] rd_ex,
    output reg        reg_we_ex,
    output reg        mem_read_ex,
    output reg        mem_write_ex,
    output reg  [1:0] load_type_ex,
    output reg        load_unsigned_ex,
    output reg  [1:0] wb_sel_ex,
    output reg  [3:0] alu_op_ex,
    output reg        alu_src_pc_ex,
    output reg        alu_src_imm_ex,
    output reg        branch_ex,
    output reg  [2:0] branch_type_ex,
    output reg        jal_ex,
    output reg        jalr_ex
);

    always @(posedge clk) begin
        if (rst || flush) begin
            valid_ex          <= 1'b0;
            pc_ex             <= 32'b0;
            pc_plus4_ex       <= 32'b0;
            imm_ex            <= 32'b0;
            rs1_raw_ex        <= 32'b0;
            rs2_raw_ex        <= 32'b0;
            rs1_ex            <= 5'b0;
            rs2_ex            <= 5'b0;
            rd_ex             <= 5'b0;
            reg_we_ex         <= 1'b0;
            mem_read_ex       <= 1'b0;
            mem_write_ex      <= 1'b0;
            load_type_ex      <= 2'b0;
            load_unsigned_ex  <= 1'b0;
            wb_sel_ex         <= 2'b0;
            alu_op_ex         <= 4'b0;
            alu_src_pc_ex     <= 1'b0;
            alu_src_imm_ex    <= 1'b0;
            branch_ex         <= 1'b0;
            branch_type_ex    <= 3'b0;
            jal_ex            <= 1'b0;
            jalr_ex           <= 1'b0;
        end else begin
            valid_ex          <= valid_id;
            pc_ex             <= pc_id;
            pc_plus4_ex       <= pc_plus4_id;
            imm_ex            <= imm_id;
            rs1_raw_ex        <= rs1_raw_id;
            rs2_raw_ex        <= rs2_raw_id;
            rs1_ex            <= rs1_id;
            rs2_ex            <= rs2_id;
            rd_ex             <= rd_id;
            reg_we_ex         <= reg_we_id;
            mem_read_ex       <= mem_read_id;
            mem_write_ex      <= mem_write_id;
            load_type_ex      <= load_type_id;
            load_unsigned_ex  <= load_unsigned_id;
            wb_sel_ex         <= wb_sel_id;
            alu_op_ex         <= alu_op_id;
            alu_src_pc_ex     <= alu_src_pc_id;
            alu_src_imm_ex    <= alu_src_imm_id;
            branch_ex         <= branch_id;
            branch_type_ex    <= branch_type_id;
            jal_ex            <= jal_id;
            jalr_ex           <= jalr_id;
        end
    end

endmodule
