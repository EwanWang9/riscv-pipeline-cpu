// 外设寄存器（MMIO），地址见 docs/memory_map.md 第 3 节
//
//   0x8000_0000 LED          写  [15:0]
//   0x8000_0004 SW           读  [15:0]
//   0x8000_0008 SEG          写  [15:0]，十六进制显示
//   0x8000_000C BTN          读  [3:0] = {BTNR, BTNL, BTND, BTNU}
//   0x8000_0010 UART_TX      写  （预留，当前忽略）
//   0x8000_0014 UART_STATUS  读  （预留，当前读 0）
//   0x8000_0018 CYCLE        读  复位后的周期数
//   0x8000_001C EXIT         写  退出码
//
// 时序与 dmem 保持一致：读数据在时钟沿锁存，下一周期（WB 阶段）输出。
// 只支持 lw/sw 整字访问；写只读寄存器无效果，读只写寄存器返回 0。
module mmio (
    input  wire        clk,
    input  wire        rst,

    input  wire [2:0]  index,            // addr[4:2]
    input  wire        write_en,         // 已包含 valid、mem_write、地址选中
    input  wire [31:0] wdata,
    output reg  [31:0] rdata,            // 下一周期有效

    input  wire [15:0] sw,               // 拨码开关（已同步到 clk 域）
    input  wire [3:0]  btn,              // 按键（已同步并消抖）
    output reg  [15:0] led,
    output wire [15:0] seg_value,        // 送数码管扫描模块
    output reg         exit_valid,       // 写过 EXIT 后保持为 1
    output reg  [31:0] exit_code
);

    localparam [2:0] R_LED = 3'd0, R_SW   = 3'd1, R_SEG   = 3'd2, R_BTN  = 3'd3,
                     R_UTX = 3'd4, R_USTA = 3'd5, R_CYCLE = 3'd6, R_EXIT = 3'd7;

    reg [15:0] seg;
    reg [31:0] cycle;

    // 写过 EXIT 后，数码管改为显示退出码
    assign seg_value = exit_valid ? exit_code[15:0] : seg;

    always @(posedge clk) begin
        if (rst) begin
            led        <= 16'b0;
            seg        <= 16'b0;
            cycle      <= 32'b0;
            exit_valid <= 1'b0;
            exit_code  <= 32'b0;
        end else begin
            cycle <= cycle + 32'd1;
            if (write_en) begin
                case (index)
                    R_LED:  led <= wdata[15:0];
                    R_SEG:  seg <= wdata[15:0];
                    R_EXIT: begin
                        exit_valid <= 1'b1;
                        exit_code  <= wdata;
                    end
                    default: ;                   // UART_TX 预留；只读寄存器写入无效果
                endcase
            end
        end
    end

    always @(posedge clk) begin
        case (index)
            R_SW:    rdata <= {16'b0, sw};
            R_BTN:   rdata <= {28'b0, btn};
            R_CYCLE: rdata <= cycle;
            default: rdata <= 32'b0;             // 只写寄存器和 UART 预留地址读 0
        endcase
    end

endmodule
