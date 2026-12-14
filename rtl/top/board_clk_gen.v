// 时钟生成：Basys3 板载 100MHz → CPU 时钟 50MHz
//
// 综合时直接例化 MMCME2_BASE 原语（不依赖 Clocking Wizard IP，仓库里不需要 .xci）：
//   VCO = 100MHz × CLKFBOUT_MULT_F / DIVCLK_DIVIDE = 1000MHz（合法范围 600～1200MHz）
//   CLKOUT0 = VCO / CLKOUT0_DIVIDE_F
// 要改频率时只改 CLKOUT0_DIVIDE_F：20 → 50MHz，25 → 40MHz，40 → 25MHz，10 → 100MHz。
//
// 仿真时（未定义 SYNTHESIS）用二分频模型代替，locked 在若干周期后拉高。
module clk_gen #(
    parameter real CLKOUT0_DIVIDE_F = 20.0
) (
    input  wire clk_in,      // 100MHz，引脚 W5
    output wire clk_out,     // CPU 时钟
    output wire locked       // 1：时钟已稳定
);

`ifdef SYNTHESIS
    wire clkfb, clk_mmcm;

    MMCME2_BASE #(
        .CLKIN1_PERIOD    (10.0),
        .DIVCLK_DIVIDE    (1),
        .CLKFBOUT_MULT_F  (10.0),
        .CLKOUT0_DIVIDE_F (CLKOUT0_DIVIDE_F)
    ) u_mmcm (
        .CLKIN1   (clk_in),
        .CLKFBIN  (clkfb),
        .CLKFBOUT (clkfb),
        .CLKOUT0  (clk_mmcm),
        .LOCKED   (locked),
        .RST      (1'b0),
        .PWRDWN   (1'b0),
        .CLKFBOUTB(), .CLKOUT0B(), .CLKOUT1(), .CLKOUT1B(), .CLKOUT2(), .CLKOUT2B(),
        .CLKOUT3(), .CLKOUT3B(), .CLKOUT4(), .CLKOUT5(), .CLKOUT6()
    );

    BUFG u_bufg (.I(clk_mmcm), .O(clk_out));
`else
    reg       clk_div = 1'b0;
    reg [3:0] lock_cnt = 4'd0;

    always @(posedge clk_in) begin
        clk_div <= ~clk_div;
        if (lock_cnt != 4'hF) lock_cnt <= lock_cnt + 4'd1;
    end

    assign clk_out = clk_div;
    assign locked  = (lock_cnt == 4'hF);
`endif

endmodule
