`timescale 1ns/1ps

// 使用实际 IF、EX、MEM 和 WB 验证冒险处理，测试端提供 ID/EX 寄存器。
module tb_ex_pipeline;

    reg clk = 1'b0;
    reg rst = 1'b1;
    integer stalls = 0;
    integer errors = 0;
    integer index;

    always #5 clk = ~clk;

    wire stall, flush_id_ex, redirect;
    wire [31:0] redirect_target, pc_id, pc_plus4_id, instr_id;
    wire valid_id;
    wire [6:0] opcode_id = instr_id[6:0];
    wire [4:0] rs1_id = instr_id[19:15];
    wire [4:0] rs2_id = instr_id[24:20];
    wire [4:0] rd_id  = instr_id[11:7];
    wire uses_rs2_id = (opcode_id == 7'b0110011) || (opcode_id == 7'b0100011) ||
                       (opcode_id == 7'b1100011);
    wire uses_rs1_id = uses_rs2_id || (opcode_id == 7'b0010011) ||
                       (opcode_id == 7'b0000011) || (opcode_id == 7'b1100111);

    wire reg_we_id, mem_read_id, mem_write_id, load_unsigned_id, illegal_id;
    wire alu_src_pc_id, alu_src_imm_id, branch_id, jal_id, jalr_id;
    wire [3:0] alu_op_id;
    wire [2:0] branch_type_id;
    wire [1:0] load_type_id, wb_sel_id;
    wire [31:0] rs1_raw_id, rs2_raw_id, imm_id;

    reg valid_ex;
    reg [31:0] pc_ex, pc_plus4_ex, imm_ex, rs1_raw_ex, rs2_raw_ex;
    reg [4:0] rs1_ex, rs2_ex, rd_ex;
    reg reg_we_ex, mem_read_ex, mem_write_ex, load_unsigned_ex;
    reg alu_src_pc_ex, alu_src_imm_ex, branch_ex, jal_ex, jalr_ex;
    reg [3:0] alu_op_ex;
    reg [2:0] branch_type_ex;
    reg [1:0] load_type_ex, wb_sel_ex;
    wire [31:0] rs1_data_ex, rs2_data_ex, alu_result_ex;

    wire valid_mem, mem_read_mem, mem_write_mem, load_unsigned_mem, reg_we_mem;
    wire [31:0] alu_result_mem, rs2_data_mem, pc_plus4_mem;
    wire [4:0] rd_mem;
    wire [1:0] load_type_mem, wb_sel_mem;

    wire valid_wb, reg_we_wb, load_unsigned_wb, w_en;
    wire [31:0] alu_result_wb, pc_plus4_wb, mem_word_wb, w_da;
    wire [4:0] rd_wb, wadd;
    wire [1:0] load_type_wb, wb_sel_wb;
    wire [15:0] led;
    wire exit_valid;
    wire [31:0] exit_code;

    if_stage #(.IMEM_DEPTH(64), .IMEM_INIT_FILE("")) u_if (
        .clk(clk), .rst(rst), .stall(stall), .redirect(redirect),
        .redirect_target(redirect_target), .pc_id(pc_id), .pc_plus4_id(pc_plus4_id),
        .instr_id(instr_id), .valid_id(valid_id)
    );

    decoder u_decoder (
        .instr(instr_id), .reg_we(reg_we_id), .alu_src_imm(alu_src_imm_id),
        .alu_op(alu_op_id), .mem_write(mem_write_id), .mem_read(mem_read_id),
        .load_type(load_type_id), .load_unsigned(load_unsigned_id), .wb_sel(wb_sel_id),
        .branch(branch_id), .branch_type(branch_type_id), .jal(jal_id), .jalr(jalr_id),
        .alu_src_pc(alu_src_pc_id), .illegal(illegal_id)
    );

    imm_gen u_imm (.instr(instr_id), .imm(imm_id));

    rf u_rf (
        .clk(clk), .rst(rst), .radd1(rs1_id), .radd2(rs2_id),
        .wadd(wadd), .w_da(w_da), .w_en(w_en),
        .r_da1(rs1_raw_id), .r_da2(rs2_raw_id)
    );

    ex_hazard_unit u_hazard (
        .valid_id(valid_id && !illegal_id), .rs1_id(rs1_id), .rs2_id(rs2_id),
        .uses_rs1_id(uses_rs1_id), .uses_rs2_id(uses_rs2_id),
        .valid_ex(valid_ex), .mem_read_ex(mem_read_ex), .rd_ex(rd_ex),
        .redirect(redirect), .stall(stall), .flush_id_ex(flush_id_ex)
    );

    // 复位、停顿或跳转时，将下一个 EX 位置标为无效。
    always @(posedge clk) begin
        valid_ex <= !rst && !flush_id_ex && valid_id && !illegal_id;
        pc_ex <= pc_id;
        pc_plus4_ex <= pc_plus4_id;
        imm_ex <= imm_id;
        rs1_raw_ex <= rs1_raw_id;
        rs2_raw_ex <= rs2_raw_id;
        rs1_ex <= rs1_id;
        rs2_ex <= rs2_id;
        rd_ex <= rd_id;
        reg_we_ex <= reg_we_id;
        mem_read_ex <= mem_read_id;
        mem_write_ex <= mem_write_id;
        load_unsigned_ex <= load_unsigned_id;
        alu_src_pc_ex <= alu_src_pc_id;
        alu_src_imm_ex <= alu_src_imm_id;
        branch_ex <= branch_id;
        jal_ex <= jal_id;
        jalr_ex <= jalr_id;
        alu_op_ex <= alu_op_id;
        branch_type_ex <= branch_type_id;
        load_type_ex <= load_type_id;
        wb_sel_ex <= wb_sel_id;
    end

    ex_forward_unit u_forward (
        .rs1_ex(rs1_ex), .rs2_ex(rs2_ex),
        .rs1_raw_ex(rs1_raw_ex), .rs2_raw_ex(rs2_raw_ex),
        .valid_mem(valid_mem), .reg_we_mem(reg_we_mem), .rd_mem(rd_mem),
        .wb_sel_mem(wb_sel_mem), .alu_result_mem(alu_result_mem), .pc_plus4_mem(pc_plus4_mem),
        .w_en(w_en), .wadd(wadd), .w_da(w_da),
        .rs1_data_ex(rs1_data_ex), .rs2_data_ex(rs2_data_ex)
    );

    ex_stage u_ex (
        .valid_ex(valid_ex), .pc_ex(pc_ex), .rs1_data_ex(rs1_data_ex), .rs2_data_ex(rs2_data_ex),
        .imm_ex(imm_ex), .alu_op_ex(alu_op_ex), .alu_src_pc_ex(alu_src_pc_ex),
        .alu_src_imm_ex(alu_src_imm_ex), .branch_ex(branch_ex), .branch_type_ex(branch_type_ex),
        .jal_ex(jal_ex), .jalr_ex(jalr_ex), .alu_result_ex(alu_result_ex),
        .redirect(redirect), .redirect_target(redirect_target)
    );

    ex_mem_reg u_ex_mem (
        .clk(clk), .rst(rst), .valid_ex(valid_ex), .alu_result_ex(alu_result_ex),
        .rs2_data_ex(rs2_data_ex), .rd_ex(rd_ex), .pc_plus4_ex(pc_plus4_ex),
        .mem_read_ex(mem_read_ex), .mem_write_ex(mem_write_ex), .load_type_ex(load_type_ex),
        .load_unsigned_ex(load_unsigned_ex), .wb_sel_ex(wb_sel_ex), .reg_we_ex(reg_we_ex),
        .valid_mem(valid_mem), .alu_result_mem(alu_result_mem),
        .rs2_data_mem(rs2_data_mem), .rd_mem(rd_mem), .pc_plus4_mem(pc_plus4_mem),
        .mem_read_mem(mem_read_mem), .mem_write_mem(mem_write_mem), .load_type_mem(load_type_mem),
        .load_unsigned_mem(load_unsigned_mem), .wb_sel_mem(wb_sel_mem), .reg_we_mem(reg_we_mem)
    );

    mem_stage #(.DMEM_DEPTH(64), .DMEM_INIT_FILE("")) u_mem (
        .clk(clk), .rst(rst), .valid_mem(valid_mem), .alu_result_mem(alu_result_mem),
        .rs2_data_mem(rs2_data_mem), .rd_mem(rd_mem), .pc_plus4_mem(pc_plus4_mem),
        .mem_read_mem(mem_read_mem), .mem_write_mem(mem_write_mem), .load_type_mem(load_type_mem),
        .load_unsigned_mem(load_unsigned_mem), .wb_sel_mem(wb_sel_mem), .reg_we_mem(reg_we_mem),
        .valid_wb(valid_wb), .alu_result_wb(alu_result_wb), .pc_plus4_wb(pc_plus4_wb),
        .rd_wb(rd_wb), .reg_we_wb(reg_we_wb), .wb_sel_wb(wb_sel_wb),
        .load_type_wb(load_type_wb), .load_unsigned_wb(load_unsigned_wb), .mem_word_wb(mem_word_wb),
        .sw(16'd0), .btn(4'd0), .led(led), .exit_valid(exit_valid), .exit_code(exit_code)
    );

    wb u_wb (
        .valid(valid_wb), .mem_word(mem_word_wb), .addr(alu_result_wb), .alu_result(alu_result_wb),
        .pc_plus4(pc_plus4_wb), .rd(rd_wb), .load_type(load_type_wb),
        .load_unsigned(load_unsigned_wb), .wb_sel(wb_sel_wb), .reg_we(reg_we_wb),
        .w_en(w_en), .wadd(wadd), .w_da(w_da)
    );

    task check_word(input [31:0] actual, input [31:0] expected, input [8*32-1:0] name);
        begin
            if (actual !== expected) begin
                $display("FAIL [%0s]: actual=%h expected=%h", name, actual, expected);
                errors = errors + 1;
            end
        end
    endtask

    always @(posedge clk) begin
        if (!rst && stall) stalls <= stalls + 1;
    end

    initial begin
        #1;
        for (index = 0; index < 64; index = index + 1) begin
            u_if.u_imem.mem[index] = 32'h0000_0013;
            u_mem.u_dmem.mem[index] = 32'b0;
        end

        u_mem.u_dmem.mem[0] = 32'd7;
        u_mem.u_dmem.mem[3] = 32'hABCD_1234;
        u_mem.u_dmem.mem[4] = 32'h0000_8000;

        u_if.u_imem.mem[ 0] = 32'h80000537;  // lui x10, 0x80000
        u_if.u_imem.mem[ 1] = 32'h000105b7;  // lui x11, 0x10
        u_if.u_imem.mem[ 2] = 32'h00100093;  // addi x1, x0, 1
        u_if.u_imem.mem[ 3] = 32'h00408093;  // addi x1, x1, 4
        u_if.u_imem.mem[ 4] = 32'h00108133;  // add x2, x1, x1
        u_if.u_imem.mem[ 5] = 32'h0005a183;  // lw x3, 0(x11)
        u_if.u_imem.mem[ 6] = 32'h00218233;  // add x4, x3, x2
        u_if.u_imem.mem[ 7] = 32'h0045a223;  // sw x4, 4(x11)
        u_if.u_imem.mem[ 8] = 32'h0045a283;  // lw x5, 4(x11)
        u_if.u_imem.mem[ 9] = 32'h0055a423;  // sw x5, 8(x11)
        u_if.u_imem.mem[10] = 32'h01100313;  // addi x6, x0, 17
        u_if.u_imem.mem[11] = 32'h00628463;  // beq x5, x6, +8
        u_if.u_imem.mem[12] = 32'h0005a623;  // sw x0, 12(x11) 被冲刷
        u_if.u_imem.mem[13] = 32'h00100393;  // addi x7, x0, 1
        u_if.u_imem.mem[14] = 32'h00039463;  // bne x7, x0, +8
        u_if.u_imem.mem[15] = 32'h00000213;  // addi x4, x0, 0 被冲刷
        u_if.u_imem.mem[16] = 32'h05100413;  // addi x8, x0, 0x51
        u_if.u_imem.mem[17] = 32'h000404e7;  // jalr x9, 0(x8)
        u_if.u_imem.mem[18] = 32'h0005a623;  // sw x0, 12(x11) 被冲刷
        u_if.u_imem.mem[19] = 32'h00000213;  // addi x4, x0, 0 被冲刷
        u_if.u_imem.mem[20] = 32'h0080066f;  // jal x12, +8
        u_if.u_imem.mem[21] = 32'h00000213;  // addi x4, x0, 0 被冲刷
        u_if.u_imem.mem[22] = 32'h0005a683;  // lw x13, 0(x11)
        u_if.u_imem.mem[23] = 32'h00d00713;  // addi x14, x0, 13 无数据依赖
        u_if.u_imem.mem[24] = 32'h01158783;  // lb x15, 17(x11)
        u_if.u_imem.mem[25] = 32'h00178813;  // addi x16, x15, 1
        u_if.u_imem.mem[26] = 32'h00452023;  // sw x4, 0(x10) LED
        u_if.u_imem.mem[27] = 32'h00052e23;  // sw x0, 28(x10) EXIT
        u_if.u_imem.mem[28] = 32'h0000006f;  // jal x0, 0

        repeat (2) @(negedge clk);
        rst = 1'b0;
    end

    initial begin
        repeat (100) begin
            @(posedge clk);
            #1;
            if (exit_valid) begin
                check_word(exit_code, 32'd0, "EXIT");
                check_word({16'b0, led}, 32'd17, "LED");
                check_word(stalls, 32'd3, "load-use stalls");
                check_word(u_rf.regs[2], 32'd10, "two MEM operands");
                check_word(u_rf.regs[4], 32'd17, "load-use and flush");
                check_word(u_rf.regs[9], 32'h0000_0048, "JALR PC+4");
                check_word(u_rf.regs[12], 32'h0000_0054, "JAL PC+4");
                check_word(u_rf.regs[14], 32'd13, "immediate not rs2");
                check_word(u_rf.regs[16], 32'hFFFF_FF81, "signed byte forwarding");
                check_word(u_mem.u_dmem.mem[1], 32'd17, "ALU to Store");
                check_word(u_mem.u_dmem.mem[2], 32'd17, "Load to Store");
                check_word(u_mem.u_dmem.mem[3], 32'hABCD_1234, "flushed Store");
                if (errors == 0) $display("PASS: EX pipeline tests passed");
                else             $display("FAIL: %0d EX pipeline check(s) failed", errors);
                $finish;
            end
        end
        $display("FAIL: timeout waiting for EXIT");
        $finish;
    end

endmodule