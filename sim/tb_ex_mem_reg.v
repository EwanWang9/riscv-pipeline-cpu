`timescale 1ns/1ps

module tb_ex_mem_reg;

    // 字段顺序：valid、地址或结果、Store 数据、rd、PC+4、读、写、访存宽度、扩展方式、写回选择、写回使能
    localparam [109:0] STORE_DATA = {
        1'b1, 32'h0001_0010, 32'hA5A5_5A5A, 5'd0, 32'h0000_0104,
        1'b0, 1'b1, 2'b01, 1'b0, 2'b00, 1'b0
    };
    localparam [109:0] LOAD_DATA = {
        1'b1, 32'h0001_0013, 32'h1234_5678, 5'd9, 32'h0000_0108,
        1'b1, 1'b0, 2'b10, 1'b1, 2'b01, 1'b1
    };
    localparam [109:0] BUBBLE_DATA = {1'b0, LOAD_DATA[108:0]};
    localparam [109:0] JAL_DATA = {
        1'b1, 32'd0, 32'd0, 5'd1, 32'h0000_0110,
        1'b0, 1'b0, 2'b00, 1'b0, 2'b10, 1'b1
    };

    reg clk = 1'b0;
    reg rst = 1'b1;
    reg [109:0] ex_data = STORE_DATA;
    wire [109:0] mem_data;

    wire        valid_ex, valid_mem;
    wire [31:0] alu_result_ex, alu_result_mem;
    wire [31:0] rs2_data_ex, rs2_data_mem;
    wire [4:0]  rd_ex, rd_mem;
    wire [31:0] pc_plus4_ex, pc_plus4_mem;
    wire        mem_read_ex, mem_read_mem;
    wire        mem_write_ex, mem_write_mem;
    wire [1:0]  load_type_ex, load_type_mem;
    wire        load_unsigned_ex, load_unsigned_mem;
    wire [1:0]  wb_sel_ex, wb_sel_mem;
    wire        reg_we_ex, reg_we_mem;

    integer errors = 0;

    always #5 clk = ~clk;

    assign {valid_ex, alu_result_ex, rs2_data_ex, rd_ex, pc_plus4_ex,
            mem_read_ex, mem_write_ex, load_type_ex, load_unsigned_ex,
            wb_sel_ex, reg_we_ex} = ex_data;

    assign mem_data = {valid_mem, alu_result_mem, rs2_data_mem, rd_mem, pc_plus4_mem,
                       mem_read_mem, mem_write_mem, load_type_mem, load_unsigned_mem,
                       wb_sel_mem, reg_we_mem};

    ex_mem_reg dut (
        .clk               (clk),
        .rst               (rst),
        .valid_ex          (valid_ex),
        .alu_result_ex     (alu_result_ex),
        .rs2_data_ex       (rs2_data_ex),
        .rd_ex             (rd_ex),
        .pc_plus4_ex       (pc_plus4_ex),
        .mem_read_ex       (mem_read_ex),
        .mem_write_ex      (mem_write_ex),
        .load_type_ex      (load_type_ex),
        .load_unsigned_ex  (load_unsigned_ex),
        .wb_sel_ex         (wb_sel_ex),
        .reg_we_ex         (reg_we_ex),
        .valid_mem         (valid_mem),
        .alu_result_mem    (alu_result_mem),
        .rs2_data_mem      (rs2_data_mem),
        .rd_mem            (rd_mem),
        .pc_plus4_mem      (pc_plus4_mem),
        .mem_read_mem      (mem_read_mem),
        .mem_write_mem     (mem_write_mem),
        .load_type_mem     (load_type_mem),
        .load_unsigned_mem (load_unsigned_mem),
        .wb_sel_mem        (wb_sel_mem),
        .reg_we_mem        (reg_we_mem)
    );

    task check_mem(input [109:0] expected, input [8*24-1:0] name);
        begin
            #1;
            if (mem_data !== expected) begin
                $display("FAIL [%0s]: mem=%h expected=%h", name, mem_data, expected);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        @(posedge clk);
        check_mem(110'b0, "reset");

        @(negedge clk);
        rst = 1'b0;
        @(posedge clk);
        check_mem(STORE_DATA, "store");

        // 输入在下降沿改变，MEM 保持到下一个上升沿
        @(negedge clk);
        ex_data = LOAD_DATA;
        check_mem(STORE_DATA, "hold until posedge");
        @(posedge clk);
        check_mem(LOAD_DATA, "load");

        // 保留访存控制，单独检查 valid 是否随气泡传递
        @(negedge clk);
        ex_data = BUBBLE_DATA;
        @(posedge clk);
        check_mem(BUBBLE_DATA, "bubble valid=0");

        @(negedge clk);
        ex_data = JAL_DATA;
        @(posedge clk);
        check_mem(JAL_DATA, "JAL after bubble");

        if (errors == 0) $display("PASS: EX/MEM register tests passed");
        else             $display("FAIL: %0d EX/MEM register test(s) failed", errors);
        $finish;
    end

endmodule