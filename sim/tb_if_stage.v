`timescale 1ns/1ps

module tb_if_stage;

    reg         clk = 0;
    reg         rst = 1;
    reg         stall = 0;
    reg         redirect = 0;
    reg  [31:0] redirect_target = 0;

    wire [31:0] pc_id, pc_plus4_id, instr_id;
    wire        valid_id;

    if_stage #(.IMEM_DEPTH(64), .IMEM_INIT_FILE("")) dut (
        .clk(clk), .rst(rst), .stall(stall),
        .redirect(redirect), .redirect_target(redirect_target),
        .pc_id(pc_id), .pc_plus4_id(pc_plus4_id),
        .instr_id(instr_id), .valid_id(valid_id)
    );

    always #5 clk = ~clk;


    integer i;

    // 每个字的低位记录字索引，检查同步读出的指令和 PC 是否对应。
    task step(input reset, input hold, input jump, input [31:0] target,
              input expected_valid, input [31:0] expected_pc);
        reg [31:0] expected_instr;
        reg [31:0] expected_pc4;
        begin
            @(negedge clk);
            rst = reset;
            stall = hold;
            redirect = jump;
            redirect_target = target;
            @(posedge clk);
            #1;
            expected_instr = expected_valid ? (32'hA000_0000 | (expected_pc >> 2)) : 32'h13;
            expected_pc4 = expected_valid ? expected_pc + 4 : 0;
            if ({valid_id, pc_id, pc_plus4_id, instr_id} !==
                {expected_valid, expected_pc, expected_pc4, expected_instr}) begin
                $display("FAIL IF @%0t: valid=%b pc=%h pc4=%h instr=%h expected_pc=%h",
                         $time, valid_id, pc_id, pc_plus4_id, instr_id, expected_pc);
                $finish;
            end
        end
    endtask

    initial begin
        for (i = 0; i < 64; i = i + 1)
            dut.u_imem.mem[i] = 32'hA000_0000 | i;

        // 输入为复位、暂停、重定向、目标地址，末两项为 IF/ID 预期状态。
        step(1, 0, 0, 0, 0, 0);
        step(0, 0, 0, 0, 1, 0);
        step(0, 0, 0, 0, 1, 4);
        step(0, 1, 0, 0, 1, 4);
        step(0, 1, 0, 0, 1, 4);
        step(0, 0, 0, 0, 1, 8);

        // 重定向优先于暂停，连续重定向仅保留最后一次的目标。
        step(0, 1, 1, 32'h40, 0, 0);
        step(0, 0, 0, 0, 1, 32'h40);
        step(0, 0, 0, 0, 1, 32'h44);
        step(0, 0, 1, 32'h80, 0, 0);
        step(0, 0, 1, 32'h10, 0, 0);
        step(0, 0, 0, 0, 1, 32'h10);
        step(0, 0, 0, 0, 1, 32'h14);
        step(1, 1, 1, 32'hF0, 0, 0);
        step(0, 0, 0, 0, 1, 0);
        $display("PASS tb_if_stage");
        $finish;
    end

endmodule
