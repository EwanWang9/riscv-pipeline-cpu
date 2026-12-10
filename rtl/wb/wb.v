// WB 阶段：选取并扩展 load 数据，选择写回来源，驱动寄存器堆写端口
//
// 基于协作参考文档中的 wb 参考实现，改动：
//   - 增加 valid：被冲刷的指令不写寄存器
//   - 增加 rd → wadd 的输出，顶层直接接寄存器堆
//
// 输出 w_en / wadd / w_da 同时也是 MEM/WB 前递的来源（C 使用）：
//   w_da 是最终结果，load 的值已完成字节选取和扩展。
module wb (
    input  wire        valid,
    input  wire [31:0] mem_word,         // 原始 32 位读数据
    input  wire [31:0] addr,             // 访存地址（= alu_result），低两位用于选字节
    input  wire [31:0] alu_result,
    input  wire [31:0] pc_plus4,
    input  wire [4:0]  rd,
    input  wire [1:0]  load_type,
    input  wire        load_unsigned,
    input  wire [1:0]  wb_sel,
    input  wire        reg_we,

    output wire        w_en,             // 接 rf 的 w_en
    output wire [4:0]  wadd,             // 接 rf 的 wadd
    output wire [31:0] w_da              // 接 rf 的 w_da
);

    localparam [1:0] W = 2'b00, H = 2'b01, B = 2'b10;
    localparam [1:0] WB_ALU = 2'b00, WB_RAM = 2'b01, WB_PC4 = 2'b10;

    reg  [7:0]  byte_data;
    wire [15:0] half_data;
    reg  [31:0] load_data;

    always @(*) begin
        case (addr[1:0])
            2'b00:   byte_data = mem_word[7:0];
            2'b01:   byte_data = mem_word[15:8];
            2'b10:   byte_data = mem_word[23:16];
            default: byte_data = mem_word[31:24];
        endcase
    end

    // 假设半字访问自然对齐（addr[0] = 0）
    assign half_data = addr[1] ? mem_word[31:16] : mem_word[15:0];

    always @(*) begin
        case (load_type)
            B:       load_data = load_unsigned ? {24'b0, byte_data}
                                               : {{24{byte_data[7]}}, byte_data};
            H:       load_data = load_unsigned ? {16'b0, half_data}
                                               : {{16{half_data[15]}}, half_data};
            default: load_data = mem_word;    // W
        endcase
    end

    assign w_da = (wb_sel == WB_PC4) ? pc_plus4  :
                  (wb_sel == WB_RAM) ? load_data :
                                       alu_result;

    assign w_en = valid && reg_we;
    assign wadd = rd;

endmodule
