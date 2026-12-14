`timescale 1ns/1ps

module tb_ex_forward_unit;

    reg [4:0] rs1_ex = 5'd5, rs2_ex = 5'd6;
    reg [31:0] rs1_raw_ex = 32'd1, rs2_raw_ex = 32'd2;
    reg valid_mem = 1'b0, reg_we_mem = 1'b0;
    reg [4:0] rd_mem = 5'd5;
    reg [1:0] wb_sel_mem = 2'b00;
    reg [31:0] alu_result_mem = 32'd55, pc_plus4_mem = 32'd256;
    reg w_en = 1'b0;
    reg [4:0] wadd = 5'd5;
    reg [31:0] w_da = 32'd95;
    wire [31:0] rs1_data_ex, rs2_data_ex;
    integer errors = 0;

    ex_forward_unit dut (
        .rs1_ex(rs1_ex), .rs2_ex(rs2_ex), .rs1_raw_ex(rs1_raw_ex), .rs2_raw_ex(rs2_raw_ex),
        .valid_mem(valid_mem), .reg_we_mem(reg_we_mem), .rd_mem(rd_mem),
        .wb_sel_mem(wb_sel_mem), .alu_result_mem(alu_result_mem), .pc_plus4_mem(pc_plus4_mem),
        .w_en(w_en), .wadd(wadd), .w_da(w_da),
        .rs1_data_ex(rs1_data_ex), .rs2_data_ex(rs2_data_ex)
    );

    task check_data(input [31:0] expected1, input [31:0] expected2, input [8*24-1:0] name);
        begin
            #1;
            if (rs1_data_ex !== expected1 || rs2_data_ex !== expected2) begin
                $display("FAIL [%0s]: rs1=%h expected=%h rs2=%h expected=%h",
                         name, rs1_data_ex, expected1, rs2_data_ex, expected2);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        check_data(32'd1, 32'd2, "raw register data");

        w_en = 1'b1;
        check_data(32'd95, 32'd2, "WB forwarding");

        valid_mem = 1'b1;
        reg_we_mem = 1'b1;
        check_data(32'd55, 32'd2, "MEM wins over WB");

        wadd = 5'd6;
        check_data(32'd55, 32'd95, "two different sources");

        wb_sel_mem = 2'b10;
        check_data(32'd256, 32'd95, "MEM PC+4 forwarding");

        wadd = 5'd5;
        wb_sel_mem = 2'b01;
        check_data(32'd1, 32'd2, "MEM load blocks old WB");

        valid_mem = 1'b0;
        check_data(32'd95, 32'd2, "invalid MEM ignored");

        rs1_ex = 5'd0;
        rs2_ex = 5'd0;
        rd_mem = 5'd0;
        wadd = 5'd0;
        valid_mem = 1'b1;
        check_data(32'd0, 32'd0, "x0 stays zero");

        if (errors == 0) $display("PASS: EX forwarding tests passed");
        else             $display("FAIL: %0d EX forwarding test(s) failed", errors);
        $finish;
    end

endmodule