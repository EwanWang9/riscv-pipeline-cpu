// IF 阶段测试：顺序取指、暂停、跳转、跳转与暂停同时发生
//
// sim/if_test.mem 中第 i 个字为 0xA000_0000 | i，
// 所以每一拍都可以检查：IF/ID 中的指令是否正是 pc_id 地址上的那条。
//
// 运行（在仓库根目录）：
//   iverilog -g2012 -o sim/tb_if_stage.vvp sim/tb_if_stage.v rtl/if/*.v
//   vvp sim/tb_if_stage.vvp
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

    integer fixture;
    initial begin
        // 命令行从仓库根目录运行，Vivado 将初始化文件导出到仿真目录。
        fixture = $fopen("sim/if_test.mem", "r");
        if (fixture != 0) begin
            $fclose(fixture);
            $readmemh("sim/if_test.mem", dut.u_imem.mem);
        end else begin
            $readmemh("if_test.mem", dut.u_imem.mem);
        end
    end

    integer errors = 0;
    integer n_seen = 0;
    reg [31:0] seen [0:63];

    // 每个时钟沿之后检查 IF/ID 的内容
    always @(posedge clk) begin
        #1;
        if (!rst) begin
            if (valid_id) begin
                if (instr_id !== (32'hA000_0000 | (pc_id >> 2))) begin
                    $display("错误 @%0t: pc_id=%h 但 instr_id=%h（指令与 PC 没对齐）", $time, pc_id, instr_id);
                    errors = errors + 1;
                end
                if (pc_plus4_id !== pc_id + 4) begin
                    $display("错误 @%0t: pc_plus4_id=%h 不等于 pc_id+4", $time, pc_plus4_id);
                    errors = errors + 1;
                end
                seen[n_seen] = pc_id;
                n_seen = n_seen + 1;
            end else if (instr_id !== 32'h0000_0013) begin
                $display("错误 @%0t: valid_id=0 但 instr_id=%h，不是 NOP", $time, instr_id);
                errors = errors + 1;
            end
        end
    end

    // 在下降沿改变输入，避免与采样沿竞争
    task cycles(input integer n);
        repeat (n) @(negedge clk);
    endtask

    // 期望 IF/ID 中依次出现的有效 PC（每拍一个，暂停时重复出现）
    reg [31:0] expected [0:63];
    integer n_expected, i;

    initial begin
        cycles(3);
        rst = 0;

        cycles(4);                                   // 顺序取指

        stall = 1; cycles(2); stall = 0;             // 暂停 2 拍

        cycles(2);
        redirect = 1; redirect_target = 32'h40;      // 跳转到 0x40
        cycles(1);
        redirect = 0;

        cycles(3);
        stall = 1; redirect = 1;                     // 跳转与暂停同时：跳转优先
        redirect_target = 32'h80;
        cycles(1);
        stall = 0; redirect = 0;

        cycles(3);

        n_expected = 0;
        for (i = 0; i < 64; i = i + 1) expected[i] = 32'hx;
        // 顺序：0,4,8,c；暂停 2 拍时 IF/ID 保持当时的 0xc（共出现 3 次），之后不跳过、接着取 0x10
        expected[0]=32'h00; expected[1]=32'h04; expected[2]=32'h08;
        expected[3]=32'h0c; expected[4]=32'h0c; expected[5]=32'h0c;
        expected[6]=32'h10; expected[7]=32'h14;
        // 跳转那一拍 IF/ID 被冲刷（无有效指令），之后从 0x40 继续
        expected[8]=32'h40; expected[9]=32'h44; expected[10]=32'h48;
        // 跳转 + 暂停同时发生：同样冲刷一拍，之后从 0x80 继续，说明跳转优先
        expected[11]=32'h80; expected[12]=32'h84; expected[13]=32'h88;
        n_expected = 14;
        if (n_seen != n_expected) begin
            $display("错误: 共出现 %0d 条有效指令，期望 %0d 条", n_seen, n_expected);
            errors = errors + 1;
        end

        $display("IF/ID 中依次出现的有效 PC：");
        for (i = 0; i < n_seen; i = i + 1) $write("%0h ", seen[i]);
        $display("");

        for (i = 0; i < n_expected; i = i + 1) begin
            if (seen[i] !== expected[i]) begin
                $display("错误: 第 %0d 条有效 PC 为 %h，期望 %h", i, seen[i], expected[i]);
                errors = errors + 1;
            end
        end

        if (errors == 0) $display("PASS：IF 阶段全部检查通过");
        else             $display("FAIL：共 %0d 处错误", errors);
        $finish;
    end

endmodule
