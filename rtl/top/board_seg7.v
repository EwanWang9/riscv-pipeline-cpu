// 4 位数码管扫描驱动：把 16 位数值以十六进制显示
//
// Basys3 的 4 位数码管共用段线，一次只能点亮一位（an 低有效），
// 所以轮流点亮每一位，切换得足够快时人眼看到的是 4 位同时亮。
// 50MHz 下 REFRESH_BITS = 18：每位亮 2^16 个周期 ≈ 1.3ms，整轮约 5.2ms（约 190Hz，无闪烁）。
//
// 段线 seg[6:0] = {CG, CF, CE, CD, CC, CB, CA}，低有效；dp 低有效。
module seg7_driver #(
    parameter REFRESH_BITS = 18
) (
    input  wire        clk,
    input  wire        rst,
    input  wire [15:0] value,       // 显示内容：value[15:12] 在最左边一位
    input  wire [3:0]  dp_on,       // 各位的小数点，1 = 点亮
    output reg  [6:0]  seg,
    output reg         dp,
    output reg  [3:0]  an
);

    reg [REFRESH_BITS-1:0] refresh;
    always @(posedge clk) begin
        if (rst) refresh <= 0;
        else     refresh <= refresh + 1'b1;
    end

    wire [1:0] digit = refresh[REFRESH_BITS-1 -: 2];

    reg [3:0] nibble;
    always @(*) begin
        case (digit)
            2'd0: nibble = value[3:0];      // 最右边一位（AN0）
            2'd1: nibble = value[7:4];
            2'd2: nibble = value[11:8];
            default: nibble = value[15:12]; // 最左边一位（AN3）
        endcase
    end

    // 高有效的段码 {g,f,e,d,c,b,a}
    function [6:0] hex7(input [3:0] h);
        case (h)
            4'h0: hex7 = 7'b0111111;  4'h1: hex7 = 7'b0000110;
            4'h2: hex7 = 7'b1011011;  4'h3: hex7 = 7'b1001111;
            4'h4: hex7 = 7'b1100110;  4'h5: hex7 = 7'b1101101;
            4'h6: hex7 = 7'b1111101;  4'h7: hex7 = 7'b0000111;
            4'h8: hex7 = 7'b1111111;  4'h9: hex7 = 7'b1101111;
            4'hA: hex7 = 7'b1110111;  4'hB: hex7 = 7'b1111100;
            4'hC: hex7 = 7'b0111001;  4'hD: hex7 = 7'b1011110;
            4'hE: hex7 = 7'b1111001;  default: hex7 = 7'b1110001;   // F
        endcase
    endfunction

    // 只在运行期间解释约定的显示码。EXIT 保持原十六进制显示。
    // F + 3 位十进制数：首位熄灭。E + 3 位十进制数：首位只亮 g 段。
    // EEEE 是错误提示。其他值中的 E、F 仍按原 hex7 表显示。
    wire signed_number = (dp_on == 4'b0000) &&
                         (value[11:8] <= 4'd9) && (value[7:4] <= 4'd9) &&
                         (value[3:0] <= 4'd9);
    wire error_mark = (dp_on == 4'b0000) && (value == 16'hEEEE);

    // 输出打一拍，避免段线上出现组合毛刺
    always @(posedge clk) begin
        if (rst) begin
            seg <= 7'h7F;
            dp  <= 1'b1;
            an  <= 4'hF;
        end else begin
            if (error_mark)
                seg <= 7'b0111111;
            else if (signed_number && digit == 2'd3 && nibble == 4'hE)
                seg <= 7'b0111111;  // 低有效，只亮中央横线 g
            else if (signed_number && digit == 2'd3 && nibble == 4'hF)
                seg <= 7'b1111111;  // 低有效，所有段熄灭
            else
                seg <= ~hex7(nibble);
            dp  <= ~dp_on[digit];
            an  <= ~(4'b0001 << digit);
        end
    end

endmodule
