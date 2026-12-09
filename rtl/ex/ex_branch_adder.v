module branch_adder (
    input  wire [31:0] pc,           // 条件分支或 JAL 指令的地址
    input  wire [31:0] imm,          // 已生成的 32 位 B 型或 J 型立即数

    output wire [31:0] branch_target // 条件分支或 JAL 的跳转目标地址
);

    // B 型、J 型立即数均已符号扩展，最低位已补零，无需再次移位
    assign branch_target = pc + imm;

endmodule