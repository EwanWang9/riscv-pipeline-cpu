// 复位同步：异步置位、同步释放
//
// 复位来源：BTNC 按下，或 MMCM 尚未锁定。
// 置位立即生效（不依赖时钟）；释放时经过 STAGES 级触发器与 clk 对齐，
// 保证所有寄存器在同一个时钟沿离开复位，不会出现亚稳态或部分寄存器先启动。
module reset_sync #(
    parameter STAGES = 4
) (
    input  wire clk,
    input  wire arst_in,     // 高有效，异步
    output wire rst_out      // 高有效，与 clk 同步释放
);

    (* ASYNC_REG = "TRUE" *)
    reg [STAGES-1:0] sync = {STAGES{1'b1}};

    always @(posedge clk or posedge arst_in) begin
        if (arst_in) sync <= {STAGES{1'b1}};
        else         sync <= {sync[STAGES-2:0], 1'b0};
    end

    assign rst_out = sync[STAGES-1];

endmodule
