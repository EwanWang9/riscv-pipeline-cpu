`timescale 1ns/1ps

module tb_alu;

    localparam [3:0] ADD    = 4'd0,
                     SUB    = 4'd1,
                     AND_OP = 4'd2,
                     OR_OP  = 4'd3,
                     XOR_OP = 4'd4,
                     SLL    = 4'd5,
                     SRL    = 4'd6,
                     SRA    = 4'd7,
                     SLT    = 4'd8,
                     SLTU   = 4'd9,
                     PASS_B = 4'd10;

    reg  [31:0] alu_a;
    reg  [31:0] alu_b;
    reg  [3:0]  alu_op;
    wire [31:0] alu_result;

    integer errors = 0;

    alu dut (
        .alu_a      (alu_a),
        .alu_b      (alu_b),
        .alu_op     (alu_op),
        .alu_result (alu_result)
    );

    // 输入改变后等待 1 ns，再检查组合逻辑输出
    task check(
        input [3:0]    op,
        input [31:0]   a,
        input [31:0]   b,
        input [31:0]   expected,
        input [8*24-1:0] name
    );
        begin
            alu_op = op;
            alu_a  = a;
            alu_b  = b;
            #1;

            if (alu_result !== expected) begin
                $display("FAIL [%0s]: a=%h b=%h result=%h expected=%h",
                         name, a, b, alu_result, expected);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        check(ADD,    32'hFFFF_FFFF, 32'd1, 32'h0000_0000, "ADD wrap");
        check(SUB,    32'd1,         32'd2, 32'hFFFF_FFFF, "SUB borrow");
        check(AND_OP, 32'hFF00_FF00, 32'h0FF0_0FF0, 32'h0F00_0F00, "AND");
        check(OR_OP,  32'hFF00_FF00, 32'h0FF0_0FF0, 32'hFFF0_FFF0, "OR");
        check(XOR_OP, 32'hFF00_FF00, 32'h0FF0_0FF0, 32'hF0F0_F0F0, "XOR");

        // 33 的低 5 位为 1，实际只移 1 位
        check(SLL, 32'd1,         32'd33, 32'h0000_0002, "SLL shift mask");
        check(SRL, 32'h8000_0000, 32'd1,  32'h4000_0000, "SRL zero fill");
        check(SRA, 32'h8000_0000, 32'd1,  32'hC000_0000, "SRA sign fill");

        // 同一组操作数分别按有符号数和无符号数比较
        check(SLT,    32'hFFFF_FFFF, 32'd1,         32'd1, "SLT negative");
        check(SLTU,   32'hFFFF_FFFF, 32'd1,         32'd0, "SLTU max");
        check(SLT,    32'd1,         32'hFFFF_FFFF, 32'd0, "SLT positive");
        check(SLTU,   32'd1,         32'hFFFF_FFFF, 32'd1, "SLTU smaller");
        check(PASS_B, 32'hDEAD_BEEF, 32'h1234_5000, 32'h1234_5000, "PASS_B");

        if (errors == 0) $display("PASS: ALU tests passed");
        else             $display("FAIL: %0d ALU test(s) failed", errors);
        $finish;
    end

endmodule