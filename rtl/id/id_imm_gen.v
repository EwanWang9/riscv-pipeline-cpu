module imm_gen (
    input  wire [31:0] instr,  // instruction：完整的32位指令
    output reg  [31:0] imm     // immediate：生成的32位立即数
);

    // {} 表示拼接；{N{某一位}} 表示把这一位重复N次
    // 符号扩展：在高位补符号位 instr[31]，保持有符号数的值
    always @(*) begin
        case (instr[6:0])      // 第一步：根据低7位 opcode 判断格式

            // I型：立即数运算、加载、JALR
            7'b0010011,
            7'b0000011,
            7'b1100111:
                imm = {{20{instr[31]}}, instr[31:20]};
                // 连续取出12位立即数，高位补20个符号位

            // S型：存储指令，如 sw
            7'b0100011:
                imm = {{20{instr[31]}},
                       instr[31:25], instr[11:7]};
                // 立即数分散在两处，先拼成12位，再符号扩展

            // B型：条件分支，如 beq
            7'b1100011:
                imm = {{19{instr[31]}},
                       instr[31], instr[7],
                       instr[30:25], instr[11:8], 1'b0};
                // 按规定重排字段；最低位补0，形成13位有符号偏移

            // U型：LUI、AUIPC
            7'b0110111,
            7'b0010111:
                imm = {instr[31:12], 12'b0};
                // 20位字段放在高位，低12位补0，不做普通符号扩展

            // J型：JAL
            7'b1101111:
                imm = {{11{instr[31]}},
                       instr[31], instr[19:12],
                       instr[20], instr[30:21], 1'b0};
                // 按规定重排字段；最低位补0，形成21位有符号偏移

            default:
                imm = 32'b0;  // 不需要立即数的指令，例如寄存器加法
        endcase
    end
endmodule