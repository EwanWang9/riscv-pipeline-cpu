// PC 寄存器与下一条指令地址的选择
//
// 时序约定（配合同步读的 BRAM 指令存储器）：
//   pc_next 在本周期内组合算出，同时送给 PC 寄存器和 IMEM 的读地址；
//   时钟沿到来时，PC 和 IMEM 同时锁存 pc_next，
//   所以下一个周期里，pc 与 IMEM 输出的指令正好是同一条，可以一起送进 IF/ID。
//
// 优先级：复位 > 跳转 > 暂停 > 顺序执行
module pc #(
    parameter [31:0] RESET_PC = 32'h0000_0000
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        stall,            // 来自冒险检测单元：保持当前 PC
    input  wire        redirect,         // 来自 EX：有效跳转，已与 valid_ex 相与
    input  wire [31:0] redirect_target,  // 来自 EX：跳转目标地址

    output reg  [31:0] pc,               // 当前正在取指的地址
    output wire [31:0] pc_plus4,         // 当前地址 + 4，随指令送往 IF/ID
    output wire [31:0] pc_next           // 下一拍的 PC，同时作为 IMEM 的读地址
);

    assign pc_plus4 = pc + 32'd4;

    assign pc_next = rst      ? RESET_PC        :
                     redirect ? redirect_target :
                     stall    ? pc              :
                                pc_plus4;

    // 复位也走 pc_next：复位期间 IMEM 同样锁存 RESET_PC，
    // 复位一结束，IMEM 输出的就是第一条指令。
    always @(posedge clk) begin
        pc <= pc_next;
    end

endmodule
