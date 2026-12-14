// 按键消抖：输入必须连续 STABLE_CYCLES 个周期保持同一电平，输出才跟着改变
//
// 机械按键按下和松开时会抖动几毫秒。50MHz 下默认 500_000 周期 = 10ms。
// 输入应先经过 sync2 同步。仿真时可把 STABLE_CYCLES 设小。
module debounce #(
    parameter WIDTH         = 1,
    parameter STABLE_CYCLES = 500_000
) (
    input  wire             clk,
    input  wire             rst,
    input  wire [WIDTH-1:0] in,      // 已同步
    output reg  [WIDTH-1:0] out
);

    localparam CW = $clog2(STABLE_CYCLES + 1);

    genvar i;
    generate
        for (i = 0; i < WIDTH; i = i + 1) begin : g_bit
            reg [CW-1:0] cnt;

            always @(posedge clk) begin
                if (rst) begin
                    cnt    <= {CW{1'b0}};
                    out[i] <= 1'b0;
                end else if (in[i] == out[i]) begin
                    cnt <= {CW{1'b0}};                  // 与当前输出一致：计数清零
                end else if (cnt == STABLE_CYCLES - 1) begin
                    cnt    <= {CW{1'b0}};
                    out[i] <= in[i];                    // 新电平保持足够久：接受
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end
        end
    endgenerate

endmodule
