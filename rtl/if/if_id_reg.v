// IF/ID 流水线寄存器
//
// 优先级：复位 = 冲刷 > 暂停 > 正常锁存
//   冲刷（flush）：EX 判定跳转时，IF 里取到的是错误路径上的指令，
//                  置 valid=0，指令换成 NOP（32'h00000013）。
//   暂停（stall）：load-use 冒险时保持不变，ID 下一拍继续处理同一条指令。
//
// 后续各级都要用 valid 屏蔽会产生后果的信号（写寄存器、写内存、跳转）。
module if_id_reg (
    input  wire        clk,
    input  wire        rst,
    input  wire        stall,            // 来自冒险检测单元
    input  wire        flush,            // 来自 EX：有效跳转时为 1（即 redirect）

    input  wire [31:0] pc_if,
    input  wire [31:0] pc_plus4_if,
    input  wire [31:0] instr_if,

    output reg  [31:0] pc_id,
    output reg  [31:0] pc_plus4_id,
    output reg  [31:0] instr_id,
    output reg         valid_id
);

    localparam [31:0] NOP = 32'h0000_0013;   // addi x0, x0, 0

    always @(posedge clk) begin
        if (rst || flush) begin
            valid_id    <= 1'b0;
            instr_id    <= NOP;
            pc_id       <= 32'b0;
            pc_plus4_id <= 32'b0;
        end else if (!stall) begin
            valid_id    <= 1'b1;
            instr_id    <= instr_if;
            pc_id       <= pc_if;
            pc_plus4_id <= pc_plus4_if;
        end
        // stall 时全部保持
    end

endmodule
