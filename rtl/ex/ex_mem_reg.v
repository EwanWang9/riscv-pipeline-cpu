// EX/MEM 流水线寄存器：将 EX 的结果与控制信号锁存到 MEM
module ex_mem_reg (
    input  wire        clk,
    input  wire        rst,

    input  wire        valid_ex,
    input  wire [31:0] alu_result_ex,   // 运算结果或访存地址
    input  wire [31:0] rs2_data_ex,     // 前递后的 Store 写入数据
    input  wire [4:0]  rd_ex,
    input  wire [31:0] pc_plus4_ex,     // 当前指令的 PC+4
    input  wire        mem_read_ex,
    input  wire        mem_write_ex,
    input  wire [1:0]  load_type_ex,
    input  wire        load_unsigned_ex,
    input  wire [1:0]  wb_sel_ex,
    input  wire        reg_we_ex,

    output reg         valid_mem,
    output reg  [31:0] alu_result_mem,
    output reg  [31:0] rs2_data_mem,
    output reg  [4:0]  rd_mem,
    output reg  [31:0] pc_plus4_mem,
    output reg         mem_read_mem,
    output reg         mem_write_mem,
    output reg  [1:0]  load_type_mem,
    output reg         load_unsigned_mem,
    output reg  [1:0]  wb_sel_mem,
    output reg         reg_we_mem
);

    always @(posedge clk) begin
        if (rst) begin
            valid_mem         <= 1'b0;
            alu_result_mem    <= 32'b0;
            rs2_data_mem      <= 32'b0;
            rd_mem            <= 5'b0;
            pc_plus4_mem      <= 32'b0;
            mem_read_mem      <= 1'b0;
            mem_write_mem     <= 1'b0;
            load_type_mem     <= 2'b0;
            load_unsigned_mem <= 1'b0;
            wb_sel_mem        <= 2'b0;
            reg_we_mem        <= 1'b0;
        end else begin
            // 气泡随流水线推进，由 valid_mem 屏蔽无效指令的访存
            valid_mem         <= valid_ex;
            alu_result_mem    <= alu_result_ex;
            rs2_data_mem      <= rs2_data_ex;
            rd_mem            <= rd_ex;
            pc_plus4_mem      <= pc_plus4_ex;
            mem_read_mem      <= mem_read_ex;
            mem_write_mem     <= mem_write_ex;
            load_type_mem     <= load_type_ex;
            load_unsigned_mem <= load_unsigned_ex;
            wb_sel_mem        <= wb_sel_ex;
            reg_we_mem        <= reg_we_ex;
        end
    end

endmodule