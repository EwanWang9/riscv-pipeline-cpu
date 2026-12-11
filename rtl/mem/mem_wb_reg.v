// MEM/WB 流水线寄存器
//
// 本设计只在 IF/ID 处暂停（load-use），EX/MEM、MEM/WB 永远不暂停、也不需要冲刷：
// 被冲刷的指令在更早的级就已经 valid=0，到这里只是随流水线流走。
// 这也保证了 dmem/mmio 在 WB 阶段输出的读数据，一定对应 MEM/WB 中的这条指令。
module mem_wb_reg (
    input  wire        clk,
    input  wire        rst,

    input  wire        valid_mem,
    input  wire [31:0] alu_result_mem,   // 运算结果，或 load 的访存地址
    input  wire [31:0] pc_plus4_mem,
    input  wire [4:0]  rd_mem,
    input  wire        reg_we_mem,
    input  wire [1:0]  wb_sel_mem,
    input  wire [1:0]  load_type_mem,
    input  wire        load_unsigned_mem,
    input  wire [1:0]  rsel_mem,         // load 数据来源：00 无（读 0），01 dmem，10 mmio

    output reg         valid_wb,
    output reg  [31:0] alu_result_wb,
    output reg  [31:0] pc_plus4_wb,
    output reg  [4:0]  rd_wb,
    output reg         reg_we_wb,
    output reg  [1:0]  wb_sel_wb,
    output reg  [1:0]  load_type_wb,
    output reg         load_unsigned_wb,
    output reg  [1:0]  rsel_wb
);

    always @(posedge clk) begin
        if (rst) begin
            valid_wb         <= 1'b0;
            alu_result_wb    <= 32'b0;
            pc_plus4_wb      <= 32'b0;
            rd_wb            <= 5'b0;
            reg_we_wb        <= 1'b0;
            wb_sel_wb        <= 2'b0;
            load_type_wb     <= 2'b0;
            load_unsigned_wb <= 1'b0;
            rsel_wb          <= 2'b0;
        end else begin
            valid_wb         <= valid_mem;
            alu_result_wb    <= alu_result_mem;
            pc_plus4_wb      <= pc_plus4_mem;
            rd_wb            <= rd_mem;
            reg_we_wb        <= reg_we_mem;
            wb_sel_wb        <= wb_sel_mem;
            load_type_wb     <= load_type_mem;
            load_unsigned_wb <= load_unsigned_mem;
            rsel_wb          <= rsel_mem;
        end
    end

endmodule
