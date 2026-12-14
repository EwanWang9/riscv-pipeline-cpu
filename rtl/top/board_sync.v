// 两级同步器：把异步输入（拨码开关、按键）同步到 clk 时钟域，避免亚稳态传播
module sync2 #(
    parameter WIDTH = 1
) (
    input  wire             clk,
    input  wire [WIDTH-1:0] d,
    output wire [WIDTH-1:0] q
);

    (* ASYNC_REG = "TRUE" *) reg [WIDTH-1:0] s1 = {WIDTH{1'b0}};
    (* ASYNC_REG = "TRUE" *) reg [WIDTH-1:0] s2 = {WIDTH{1'b0}};

    always @(posedge clk) begin
        s1 <= d;
        s2 <= s1;
    end

    assign q = s2;

endmodule
