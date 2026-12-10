// IF 阶段：把 pc、imem、if_id_reg 连在一起，顶层只需要例化这一个模块
//
// 对外接口：
//   输入  stall                    来自冒险检测单元（ID）
//   输入  redirect, redirect_target 来自 EX：
//           redirect        = valid_ex & (branch_taken | jal | jalr)
//           redirect_target = jalr ? {alu_result_ex[31:1], 1'b0} : branch_target_ex
//   输出  pc_id, pc_plus4_id, instr_id, valid_id  送往 ID 阶段
module if_stage #(
    parameter [31:0] RESET_PC        = 32'h0000_0000,
    parameter        IMEM_DEPTH      = 4096,
    parameter        IMEM_INIT_FILE  = "imem.mem"
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        stall,
    input  wire        redirect,
    input  wire [31:0] redirect_target,

    output wire [31:0] pc_id,
    output wire [31:0] pc_plus4_id,
    output wire [31:0] instr_id,
    output wire        valid_id
);

    wire [31:0] pc_if, pc_plus4_if, pc_next, instr_if;

    pc #(.RESET_PC(RESET_PC)) u_pc (
        .clk             (clk),
        .rst             (rst),
        .stall           (stall),
        .redirect        (redirect),
        .redirect_target (redirect_target),
        .pc              (pc_if),
        .pc_plus4        (pc_plus4_if),
        .pc_next         (pc_next)
    );

    imem #(.DEPTH_WORDS(IMEM_DEPTH), .INIT_FILE(IMEM_INIT_FILE)) u_imem (
        .clk   (clk),
        .addr  (pc_next),
        .instr (instr_if)
    );

    // 跳转时冲刷 IF/ID；跳转优先于暂停（pc 模块里同样如此）
    if_id_reg u_if_id (
        .clk         (clk),
        .rst         (rst),
        .stall       (stall),
        .flush       (redirect),
        .pc_if       (pc_if),
        .pc_plus4_if (pc_plus4_if),
        .instr_if    (instr_if),
        .pc_id       (pc_id),
        .pc_plus4_id (pc_plus4_id),
        .instr_id    (instr_id),
        .valid_id    (valid_id)
    );

endmodule
