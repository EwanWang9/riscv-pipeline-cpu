// EX 操作数前递：较新的 MEM 写回优先于 WB
module ex_forward_unit (
    input  wire [4:0]  rs1_ex,
    input  wire [4:0]  rs2_ex,
    input  wire [31:0] rs1_raw_ex,       // ID/EX 保存的 rs1 读值
    input  wire [31:0] rs2_raw_ex,       // ID/EX 保存的 rs2 读值

    input  wire        valid_mem,
    input  wire        reg_we_mem,
    input  wire [4:0]  rd_mem,
    input  wire [1:0]  wb_sel_mem,
    input  wire [31:0] alu_result_mem,
    input  wire [31:0] pc_plus4_mem,

    input  wire        w_en,
    input  wire [4:0]  wadd,
    input  wire [31:0] w_da,             // WB 的最终写回值

    output wire [31:0] rs1_data_ex,
    output wire [31:0] rs2_data_ex
);

    localparam [1:0] WB_ALU = 2'b00, WB_PC4 = 2'b10;

    wire mem_writes_rd = valid_mem && reg_we_mem && (rd_mem != 5'd0);
    wire wb_writes_rd  = w_en && (wadd != 5'd0);

    wire mem_match_rs1 = mem_writes_rd && (rd_mem == rs1_ex);
    wire mem_match_rs2 = mem_writes_rd && (rd_mem == rs2_ex);
    wire wb_match_rs1  = wb_writes_rd && (wadd == rs1_ex);
    wire wb_match_rs2  = wb_writes_rd && (wadd == rs2_ex);

    wire mem_ready = (wb_sel_mem == WB_ALU) || (wb_sel_mem == WB_PC4);
    wire [31:0] mem_value = (wb_sel_mem == WB_PC4) ? pc_plus4_mem : alu_result_mem;

    // MEM 中的 Load 尚未产生写回值，相关指令由冒险检测单元停顿。
    // MEM 命中时，不能回退到较旧的 WB 结果。
    assign rs1_data_ex = (rs1_ex == 5'd0) ? 32'd0 :
                         mem_match_rs1 ? (mem_ready ? mem_value : rs1_raw_ex) :
                         wb_match_rs1  ? w_da : rs1_raw_ex;
    assign rs2_data_ex = (rs2_ex == 5'd0) ? 32'd0 :
                         mem_match_rs2 ? (mem_ready ? mem_value : rs2_raw_ex) :
                         wb_match_rs2  ? w_da : rs2_raw_ex;

endmodule