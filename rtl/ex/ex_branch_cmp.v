module branch_cmp (
    input  wire [31:0] r_da1,       // EX 阶段第一个操作数
    input  wire [31:0] r_da2,       // EX 阶段第二个操作数
    input  wire        branch,      // 当前是否为有效的条件分支指令
    input  wire [2:0]  branch_type, // 比较条件，沿用 funct3 编码

    output wire        branch_taken // 1：条件满足，需要跳转
);

    reg condition_met;

    always @(*) begin
        case (branch_type)
            3'b000: // BEQ：相等
                condition_met = (r_da1 == r_da2);

            3'b001: // BNE：不等
                condition_met = (r_da1 != r_da2);

            3'b100: // BLT：有符号小于
                condition_met = ($signed(r_da1) < $signed(r_da2));

            3'b101: // BGE：有符号大于等于
                condition_met = ($signed(r_da1) >= $signed(r_da2));

            3'b110: // BLTU：无符号小于
                condition_met = (r_da1 < r_da2);

            3'b111: // BGEU：无符号大于等于
                condition_met = (r_da1 >= r_da2);

            default:
                condition_met = 1'b0;
        endcase
    end

    assign branch_taken = branch && condition_met;

endmodule