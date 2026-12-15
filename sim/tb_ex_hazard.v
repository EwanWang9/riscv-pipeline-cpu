`timescale 1ns/1ps

module tb_ex_hazard;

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

    ex_forward_unit u_forward (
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

    reg valid_id = 1'b1, valid_ex = 1'b1;
    reg [4:0] rs1_id = 5'd5, rs2_id = 5'd6, rd_ex = 5'd5;
    reg uses_rs1_id = 1'b1, uses_rs2_id = 1'b0;
    reg mem_read_ex = 1'b0, redirect = 1'b0;
    wire stall, flush_id_ex;


    ex_hazard_unit u_hazard (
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
        check_data(32'd1, 32'd2, "raw register data");

        w_en = 1'b1;
        check_data(32'd95, 32'd2, "WB forwarding");

        valid_mem = 1'b1;
        reg_we_mem = 1'b1;
        check_data(32'd55, 32'd2, "MEM wins over WB");

        // 两个源寄存器可同时命中 MEM，也可分别命中 MEM 和 WB。
        rs2_ex = 5'd5;
        check_data(32'd55, 32'd55, "both from MEM");
        rs2_ex = 5'd6;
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

        // 仅实际使用的源寄存器参与 Load-use 检测。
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

        rd_ex = 5'd6;
        mem_read_ex = 1'b0;
        redirect = 1'b1;
        check_control(2'b01, "redirect only");

        if (errors == 0) $display("PASS tb_ex_hazard");
        else             $display("FAIL tb_ex_hazard: %0d errors", errors);
        $finish;
    end

endmodule
