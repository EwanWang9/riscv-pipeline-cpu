// Load-use 检测与 ID/EX 清除控制
module ex_hazard_unit (
    input  wire        valid_id,
    input  wire [4:0]  rs1_id,
    input  wire [4:0]  rs2_id,
    input  wire        uses_rs1_id,
    input  wire        uses_rs2_id,

    input  wire        valid_ex,
    input  wire        mem_read_ex,
    input  wire [4:0]  rd_ex,
    input  wire        redirect,

    output wire        stall,       // 保持 PC 和 IF/ID
    output wire        flush_id_ex  // 使下一个 EX 位置无效
);

    wire load_use = valid_id && valid_ex && mem_read_ex && (rd_ex != 5'd0) &&
                    ((uses_rs1_id && (rs1_id == rd_ex)) ||
                     (uses_rs2_id && (rs2_id == rd_ex)));

    // 跳转时丢弃 ID 中的指令，不再为它生成停顿。
    assign stall       = load_use && !redirect;
    assign flush_id_ex = redirect || stall;

endmodule