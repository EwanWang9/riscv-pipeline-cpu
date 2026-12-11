// 数据存储器：同步读、按字节写，Vivado 会综合成带字节写使能的 BRAM
//
// 地址按内存地图：DMEM 从 0x0001_0000 开始，默认 16KB（4096 个字）。
// 本模块只看字索引 addr[AW+1:2]，是否落在 DMEM 范围内由 mem_stage 译码。
//
// 写：we[i] = 1 时写入 wdata 的第 i 个字节（小端：byte0 = [7:0]）。
//     SB/SH 的数据由 mem_stage 复制到所有字节通道，再由 we 选出要写的那几个字节。
// 读：时钟沿锁存地址，下一周期（WB 阶段）输出整个字；字节选取和扩展由 wb 模块完成。
module dmem #(
    parameter DEPTH_WORDS = 4096,        // 16KB；修改时同步修改 docs/memory_map.md
    parameter INIT_FILE   = "dmem.mem"   // .rodata 和 .data 的初值，由软件构建生成
) (
    input  wire        clk,
    input  wire [31:0] addr,
    input  wire [3:0]  we,
    input  wire [31:0] wdata,
    output reg  [31:0] rdata
);

    localparam AW = $clog2(DEPTH_WORDS);

    (* ram_style = "block" *)
    reg [31:0] mem [0:DEPTH_WORDS-1];

    wire [AW-1:0] idx = addr[AW+1:2];

    initial begin
        if (INIT_FILE != "") $readmemh(INIT_FILE, mem);
        rdata = 32'b0;
    end

    // Vivado 字节写使能 BRAM 的标准写法
    integer i;
    always @(posedge clk) begin
        for (i = 0; i < 4; i = i + 1) begin
            if (we[i]) mem[idx][8*i +: 8] <= wdata[8*i +: 8];
        end
        rdata <= mem[idx];
    end

endmodule
