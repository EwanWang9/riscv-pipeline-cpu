`timescale 1ns/1ps

module tb_ex_hazard_unit;

    reg valid_id = 1'b1, valid_ex = 1'b1;
    reg [4:0] rs1_id = 5'd5, rs2_id = 5'd6, rd_ex = 5'd5;
    reg uses_rs1_id = 1'b1, uses_rs2_id = 1'b0;
    reg mem_read_ex = 1'b0, redirect = 1'b0;
    wire stall, flush_id_ex;
    integer errors = 0;

    ex_hazard_unit dut (
        .valid_id(valid_id), .rs1_id(rs1_id), .rs2_id(rs2_id),
        .uses_rs1_id(uses_rs1_id), .uses_rs2_id(uses_rs2_id),
        .valid_ex(valid_ex), .mem_read_ex(mem_read_ex), .rd_ex(rd_ex),
        .redirect(redirect), .stall(stall), .flush_id_ex(flush_id_ex)
    );

    task check_control(input [1:0] expected, input [8*24-1:0] name);
        begin
            #1;
            if ({stall, flush_id_ex} !== expected) begin
                $display("FAIL [%0s]: stall/flush=%b expected=%b",
                         name, {stall, flush_id_ex}, expected);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        check_control(2'b00, "ALU dependency");

        mem_read_ex = 1'b1;
        check_control(2'b11, "load-use rs1");

        rd_ex = 5'd6;
        check_control(2'b00, "unused rs2");

        uses_rs2_id = 1'b1;
        check_control(2'b11, "load-use rs2");

        redirect = 1'b1;
        check_control(2'b01, "redirect overrides stall");

        redirect = 1'b0;
        valid_id = 1'b0;
        check_control(2'b00, "invalid ID");

        valid_id = 1'b1;
        valid_ex = 1'b0;
        check_control(2'b00, "invalid EX");

        valid_ex = 1'b1;
        rd_ex = 5'd0;
        rs1_id = 5'd0;
        check_control(2'b00, "load to x0");

        if (errors == 0) $display("PASS: EX hazard tests passed");
        else             $display("FAIL: %0d EX hazard test(s) failed", errors);
        $finish;
    end

endmodule