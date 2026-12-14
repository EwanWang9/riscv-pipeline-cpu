// EX 阶段：计算 ALU 结果、判断条件分支并生成重定向地址
module ex_stage (
    input  wire        valid_ex,          // EX 中的指令有效
    input  wire [31:0] pc_ex,             // 当前指令地址
    input  wire [31:0] rs1_data_ex,       // 前递后的第一个寄存器操作数
    input  wire [31:0] rs2_data_ex,       // 前递后的第二个寄存器操作数
    input  wire [31:0] imm_ex,            // 已扩展的立即数
    input  wire [3:0]  alu_op_ex,         // ALU 运算选择
    input  wire        alu_src_pc_ex,     // 1：操作数 A 取 PC
    input  wire        alu_src_imm_ex,    // 1：操作数 B 取立即数
    input  wire        branch_ex,         // 条件分支指令
    input  wire [2:0]  branch_type_ex,    // 条件分支比较方式
    input  wire        jal_ex,
    input  wire        jalr_ex,

    output wire [31:0] alu_result_ex,     // 运算结果或访存地址
    output wire        redirect,          // 请求 IF 更新 PC
    output wire [31:0] redirect_target    // redirect 为 1 时有效
);

    wire [31:0] alu_a;
    wire [31:0] alu_b;
    wire        branch_taken;
    wire [31:0] branch_target;

    assign alu_a = alu_src_pc_ex  ? pc_ex  : rs1_data_ex;
    assign alu_b = alu_src_imm_ex ? imm_ex : rs2_data_ex;

    alu u_alu (
        .alu_a      (alu_a),
        .alu_b      (alu_b),
        .alu_op     (alu_op_ex),
        .alu_result (alu_result_ex)
    );

    branch_cmp u_branch_cmp (
        .r_da1        (rs1_data_ex),
        .r_da2        (rs2_data_ex),
        .branch       (branch_ex),
        .branch_type  (branch_type_ex),
        .branch_taken (branch_taken)
    );

    branch_adder u_branch_adder (
        .pc            (pc_ex),
        .imm           (imm_ex),
        .branch_target (branch_target)
    );

    // 气泡和已冲刷的指令不能发出跳转请求
    assign redirect = valid_ex && (branch_taken || jal_ex || jalr_ex);

    // JALR 的目标为 rs1 + imm，地址最低位清零
    assign redirect_target = jalr_ex ? {alu_result_ex[31:1], 1'b0} : branch_target;

endmodule