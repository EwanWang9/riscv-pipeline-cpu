module alu (
    input  wire [31:0] alu_a,      // 第一个操作数
    input  wire [31:0] alu_b,      // 第二个操作数
    input  wire [3:0]  alu_op,     // 运算选择
    output reg  [31:0] alu_result  // 运算结果
);

    localparam [3:0] ALU_ADD    = 4'd0,
                     ALU_SUB    = 4'd1,
                     ALU_AND    = 4'd2,
                     ALU_OR     = 4'd3,
                     ALU_XOR    = 4'd4,
                     ALU_SLL    = 4'd5,
                     ALU_SRL    = 4'd6,
                     ALU_SRA    = 4'd7,
                     ALU_SLT    = 4'd8,
                     ALU_SLTU   = 4'd9,
                     ALU_PASS_B = 4'd10;

    // RV32 移位量取第二个操作数的低 5 位
    wire [4:0] shift_amount = alu_b[4:0];

    always @(*) begin
        case (alu_op)
            ALU_ADD:    alu_result = alu_a + alu_b;
            ALU_SUB:    alu_result = alu_a - alu_b;
            ALU_AND:    alu_result = alu_a & alu_b;
            ALU_OR:     alu_result = alu_a | alu_b;
            ALU_XOR:    alu_result = alu_a ^ alu_b;
            ALU_SLL:    alu_result = alu_a << shift_amount;
            ALU_SRL:    alu_result = alu_a >> shift_amount;
            ALU_SRA:    alu_result = $signed(alu_a) >>> shift_amount;
            ALU_SLT:    alu_result = ($signed(alu_a) < $signed(alu_b)) ? 32'd1 : 32'd0;
            ALU_SLTU:   alu_result = (alu_a < alu_b) ? 32'd1 : 32'd0;
            ALU_PASS_B: alu_result = alu_b;
            default:    alu_result = 32'd0;
        endcase
    end

endmodule