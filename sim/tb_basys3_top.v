`timescale 1ns/1ps

module tb_basys3_top;

    reg        clk = 0;                 // 100MHz
    reg        btnC = 0, btnU = 0, btnD = 0, btnL = 0, btnR = 0;
    reg [15:0] sw = 16'h0000;
    wire [15:0] led;
    wire [6:0]  seg;
    wire        dp;
    wire [3:0]  an;

    always #5 clk = ~clk;

    basys3_top #(
        .IMEM_INIT_FILE   (""),
        .DMEM_INIT_FILE   (""),
        .DEBOUNCE_CYCLES  (4),
        .SEG_REFRESH_BITS (4)
    ) dut (
        .clk(clk), .btnC(btnC), .btnU(btnU), .btnD(btnD), .btnL(btnL), .btnR(btnR),
        .sw(sw), .led(led), .seg(seg), .dp(dp), .an(an)
    );

    // 轮询开关与按键。BTNU 切换显示内容，BTND 写 EXIT 后自跳转。
    integer i;
    initial begin
        for (i = 0; i < 4096; i = i + 1)
            dut.u_cpu.u_if.u_imem.mem[i] = 32'h0000_0013;
        dut.u_cpu.u_if.u_imem.mem[ 0] = 32'h80000437;  // lui s0, 0x80000
        dut.u_cpu.u_if.u_imem.mem[ 1] = 32'h00442283;  // lw t0, 4(s0)
        dut.u_cpu.u_if.u_imem.mem[ 2] = 32'h00542023;  // sw t0, 0(s0)
        dut.u_cpu.u_if.u_imem.mem[ 3] = 32'h00c42303;  // lw t1, 12(s0)
        dut.u_cpu.u_if.u_imem.mem[ 4] = 32'h00237393;  // andi t2, t1, 2
        dut.u_cpu.u_if.u_imem.mem[ 5] = 32'h02039263;  // bne t2, zero, finish
        dut.u_cpu.u_if.u_imem.mem[ 6] = 32'h00137393;  // andi t2, t1, 1
        dut.u_cpu.u_if.u_imem.mem[ 7] = 32'h00039a63;  // bne t2, zero, show_sw
        dut.u_cpu.u_if.u_imem.mem[ 8] = 32'h01842e03;  // lw t3, 24(s0)
        dut.u_cpu.u_if.u_imem.mem[ 9] = 32'h016e5e13;  // srli t3, t3, 22
        dut.u_cpu.u_if.u_imem.mem[10] = 32'h01c42423;  // sw t3, 8(s0)
        dut.u_cpu.u_if.u_imem.mem[11] = 32'hfd9ff06f;  // jal zero, loop
        dut.u_cpu.u_if.u_imem.mem[12] = 32'h00542423;  // sw t0, 8(s0)
        dut.u_cpu.u_if.u_imem.mem[13] = 32'hfd1ff06f;  // jal zero, loop
        dut.u_cpu.u_if.u_imem.mem[14] = 32'h0aa00e93;  // addi t4, zero, 170
        dut.u_cpu.u_if.u_imem.mem[15] = 32'h01d42e23;  // sw t4, 28(s0)
        dut.u_cpu.u_if.u_imem.mem[16] = 32'h0000006f;  // jal zero, 0
    end

    integer errors = 0;

    task wait_cpu(input integer n);       // 等待 n 个 CPU 时钟（50MHz）
        repeat (n) @(negedge dut.cpu_clk);
    endtask

    task check(input cond, input [8*40-1:0] name);
        if (cond !== 1'b1) begin
            $display("错误 [%0s] @%0t: led=%h seg_value=%h exit=%b",
                     name, $time, led, dut.seg_value, dut.exit_valid);
            errors = errors + 1;
        end
    endtask

    // 高有效段码 {g,f,e,d,c,b,a}，与 seg7_driver 相同
    function [6:0] hex7(input [3:0] h);
        case (h)
            4'h0: hex7 = 7'b0111111;  4'h1: hex7 = 7'b0000110;
            4'h2: hex7 = 7'b1011011;  4'h3: hex7 = 7'b1001111;
            4'h4: hex7 = 7'b1100110;  4'h5: hex7 = 7'b1101101;
            4'h6: hex7 = 7'b1111101;  4'h7: hex7 = 7'b0000111;
            4'h8: hex7 = 7'b1111111;  4'h9: hex7 = 7'b1101111;
            4'hA: hex7 = 7'b1110111;  4'hB: hex7 = 7'b1111100;
            4'hC: hex7 = 7'b0111001;  4'hD: hex7 = 7'b1011110;
            4'hE: hex7 = 7'b1111001;  default: hex7 = 7'b1110001;
        endcase
    endfunction

    // 扫描一整轮，检查数码管 4 位显示的就是 expected，并返回小数点状态
    reg [3:0] seen_digits;
    reg [3:0] seen_dp;
    task check_display(input [15:0] expected, input [3:0] expected_dp, input [8*40-1:0] name);
        integer k;
        reg [3:0] nib;
        reg [1:0] digit_index;
        begin
            seen_digits = 0;
            seen_dp     = 0;
            for (k = 0; k < 200 && seen_digits != 4'hF; k = k + 1) begin
                @(posedge dut.cpu_clk); #1;
                case (an)
                    4'b1110: digit_index = 0;
                    4'b1101: digit_index = 1;
                    4'b1011: digit_index = 2;
                    4'b0111: digit_index = 3;
                    default: digit_index = 2'bxx;
                endcase
                nib = expected[4*digit_index +: 4];
                if (an !== 4'hF) begin
                    if (^an === 1'bx || (an != 4'b1110 && an != 4'b1101 && an != 4'b1011 && an != 4'b0111)) begin
                        $display("错误 [%0s]: 位选 an=%b 不是独热低有效", name, an);
                        errors = errors + 1;
                    end else begin
                        if (seg !== ~hex7(nib)) begin
                            $display("错误 [%0s]: an=%b 时 seg=%b，期望显示 %h", name, an, seg, nib);
                            errors = errors + 1;
                        end
                        seen_digits = seen_digits | ~an;
                        if (dp !== ~expected_dp[digit_index]) begin
                            $display("FAIL DP: an=%b dp=%b", an, dp);
                            errors = errors + 1;
                        end
                        if (!dp) seen_dp = seen_dp | ~an;
                    end
                end
            end
            if (seen_digits != 4'hF) begin
                $display("错误 [%0s]: 200 个周期内没有扫描完 4 位", name);
                errors = errors + 1;
            end
            if (seen_dp != expected_dp) begin
                $display("错误 [%0s]: 小数点 %b，期望 %b", name, seen_dp, expected_dp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        // 等待时钟锁定、复位释放
        wait (dut.rst === 1'b0);
        @(negedge dut.cpu_clk);
        $display("复位释放 @%0t", $time);

        // 1. LED 跟随开关
        sw = 16'hA5C3;
        wait_cpu(60);
        check(led == 16'hA5C3, "LED = SW");
        sw = 16'h1234;
        wait_cpu(60);
        check(led == 16'h1234, "LED 跟随开关变化");

        // 2. 默认显示 CYCLE >> 22：仿真时间很短，应为 0
        check(dut.seg_value == 16'h0000, "默认显示计数器");
        check_display(16'h0000, 4'b0000, "数码管显示 0000");

        // 3. 按住 BTNU：数码管显示开关值
        @(negedge dut.cpu_clk);
        btnU = 1;
        wait_cpu(60);
        check(dut.seg_value == 16'h1234, "BTNU 显示开关");
        check_display(16'h1234, 4'b0000, "数码管显示 1234");
        @(negedge dut.cpu_clk);
        sw = 16'hBEEF;
        wait_cpu(60);
        check_display(16'hBEEF, 4'b0000, "数码管显示 BEEF");
        @(negedge dut.cpu_clk);
        btnU = 0;
        wait_cpu(60);
        check(dut.seg_value == 16'h0000, "松开 BTNU 回到计数器");

        // 4. 按键抖动：短于消抖时间的脉冲不应被接受
        @(negedge dut.cpu_clk);
        btnD = 1;
        wait_cpu(1);
        btnD = 0;
        wait_cpu(60);
        check(dut.exit_valid == 1'b0, "抖动脉冲被消除");

        // 5. 按 BTND：EXIT = 0xAA，数码管显示 00AA，最右边小数点亮
        btnD = 1;
        wait_cpu(60);
        btnD = 0;
        check(dut.exit_valid == 1'b1, "BTND 写 EXIT");
        check(dut.u_cpu.exit_code == 32'hAA, "退出码 0xAA");
        check_display(16'h00AA, 4'b0001, "数码管显示 00AA 且小数点亮");

        // 6. 程序停止后，LED 不再跟随开关
        @(negedge dut.cpu_clk);
        sw = 16'h0F0F;
        wait_cpu(60);
        check(led == 16'hBEEF, "停止后 LED 保持");

        // 7. 按 BTNC 复位：程序重新开始
        btnL = 1;
        btnR = 1;
        wait_cpu(12);
        check(dut.btn_clean == 4'b1100, "BTNL/BTNR mapping");
        btnL = 0;
        btnR = 0;
        wait_cpu(12);
        check(dut.btn_clean == 0, "button release");
        btnC = 1;
        wait_cpu(10);
        check(dut.rst == 1'b1, "BTNC 触发复位");
        btnC = 0;
        wait (dut.rst === 1'b0);
        @(negedge dut.cpu_clk);
        wait_cpu(60);
        check(dut.exit_valid == 1'b0, "复位清除 EXIT");
        check(led == 16'h0F0F, "复位后程序重新运行");

        if (errors == 0) $display("PASS tb_basys3_top");
        else             $display("FAIL：共 %0d 处错误", errors);
        $finish;
    end

    initial begin
        #2_000_000;
        $display("FAIL：超时");
        $finish;
    end

endmodule
