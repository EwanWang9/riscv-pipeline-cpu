// 指令存储器：同步读，Vivado 会综合成 BRAM
//
// 地址按内存地图：IMEM 从 0x0000_0000 开始，默认 16KB（4096 个字）。
// addr 是字节地址，用 addr[AW+1:2] 作为字索引（默认 addr[13:2]）。
// 超出容量的高位地址被忽略（会发生地址混叠），由软件保证程序不超过 IMEM 大小。
module imem #(
    parameter DEPTH_WORDS = 4096,        // 16KB；修改时同步修改 docs/memory_map.md
    parameter INIT_FILE   = "imem.mem"   // $readmemh 格式，每行一个 32 位十六进制字
) (
    input  wire        clk,
    input  wire [31:0] addr,             // 接 pc 模块的 pc_next
    output reg  [31:0] instr             // 下一个周期输出 addr 处的指令
);

    localparam AW = $clog2(DEPTH_WORDS);

    (* ram_style = "block" *)
    reg [31:0] mem [0:DEPTH_WORDS-1];

    initial begin
        if (INIT_FILE != "") $readmemh(INIT_FILE, mem);
        instr = 32'h0000_0013;           // 上电时输出 NOP
    end

    always @(posedge clk) begin
        instr <= mem[addr[AW+1:2]];
    end

endmodule
