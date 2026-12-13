// MEM 阶段：地址译码、数据存储器、外设寄存器、MEM/WB 寄存器
//
// 输入来自 EX/MEM 寄存器（C 负责），端口名统一用 _mem 后缀，控制信号编码沿用 decoder：
//   load_type：W=00, H=01, B=10（Store 共用）；wb_sel：ALU=00, RAM=01, PC4=10
//
// 地址译码（docs/memory_map.md）：
//   DMEM  0x0001_0000 ~ 0x0001_3FFF（默认 16KB）
//   MMIO  0x8000_0000 ~ 0x8000_001F
//   其余为未映射地址：读返回 0，写被忽略，仿真时打印警告
//
// 输出：MEM/WB 寄存器内容（_wb 后缀），以及 WB 阶段使用的原始读数据 mem_word_wb。
// 字节/半字的选取和符号扩展在 wb 模块中完成。
module mem_stage #(
    parameter DMEM_DEPTH     = 4096,
    parameter DMEM_INIT_FILE = "dmem.mem"
) (
    input  wire        clk,
    input  wire        rst,

    // ---- 来自 EX/MEM ----
    input  wire        valid_mem,
    input  wire [31:0] alu_result_mem,   // 访存地址（load/store），或运算结果
    input  wire [31:0] rs2_data_mem,     // store 写入的数据，必须是前递之后的值
    input  wire [4:0]  rd_mem,
    input  wire [31:0] pc_plus4_mem,
    input  wire        mem_read_mem,
    input  wire        mem_write_mem,
    input  wire [1:0]  load_type_mem,
    input  wire        load_unsigned_mem,
    input  wire [1:0]  wb_sel_mem,
    input  wire        reg_we_mem,

    // ---- 送往 WB ----
    output wire        valid_wb,
    output wire [31:0] alu_result_wb,
    output wire [31:0] pc_plus4_wb,
    output wire [4:0]  rd_wb,
    output wire        reg_we_wb,
    output wire [1:0]  wb_sel_wb,
    output wire [1:0]  load_type_wb,
    output wire        load_unsigned_wb,
    output wire [31:0] mem_word_wb,      // load 读出的原始 32 位字

    // ---- 板上外设 ----
    input  wire [15:0] sw,
    input  wire [3:0]  btn,
    output wire [15:0] led,
    output wire [15:0] seg_value,
    output wire        exit_valid,
    output wire [31:0] exit_code
);

    localparam [1:0] W = 2'b00, H = 2'b01, B = 2'b10;
    localparam [1:0] RSEL_NONE = 2'b00, RSEL_DMEM = 2'b01, RSEL_MMIO = 2'b10;
    localparam       DMEM_AW   = $clog2(DMEM_DEPTH);

    wire [31:0] addr = alu_result_mem;

    // ---------------- 地址译码 ----------------
    wire sel_dmem = (addr[31:16] == 16'h0001) && ((addr[15:0] >> (DMEM_AW + 2)) == 0);
    wire sel_mmio = (addr[31:5]  == 27'h400_0000);    // 0x8000_0000 ~ 0x8000_001F

    // DMEM 要求自然对齐，MMIO 仅接受对齐的整字访问。
    wire aligned = (load_type_mem == B) ||
                   ((load_type_mem == H) && !addr[0]) ||
                   ((load_type_mem == W) && (addr[1:0] == 2'b00));
    wire dmem_access = sel_dmem && aligned;
    wire mmio_access = sel_mmio && aligned && (load_type_mem == W);

    wire do_store = !rst && valid_mem && mem_write_mem;
    wire do_load  = !rst && valid_mem && mem_read_mem;

    // ---------------- Store：字节写使能和数据通道 ----------------
    reg [3:0]  byte_we;
    reg [31:0] store_data;

    always @(*) begin
        case (load_type_mem)
            B: begin
                byte_we    = 4'b0001 << addr[1:0];
                store_data = {4{rs2_data_mem[7:0]}};
            end
            H: begin
                byte_we    = addr[1] ? 4'b1100 : 4'b0011;
                store_data = {2{rs2_data_mem[15:0]}};
            end
            default: begin                                   // W
                byte_we    = 4'b1111;
                store_data = rs2_data_mem;
            end
        endcase
    end

    // ---------------- 数据存储器 ----------------
    wire [31:0] dmem_rdata;

    dmem #(.DEPTH_WORDS(DMEM_DEPTH), .INIT_FILE(DMEM_INIT_FILE)) u_dmem (
        .clk   (clk),
        .addr  (addr),
        .we    ((do_store && dmem_access) ? byte_we : 4'b0000),
        .wdata (store_data),
        .rdata (dmem_rdata)
    );

    // ---------------- 外设寄存器 ----------------
    wire [31:0] mmio_rdata;

    mmio u_mmio (
        .clk        (clk),
        .rst        (rst),
        .index      (addr[4:2]),
        .write_en   (do_store && mmio_access),
        .wdata      (rs2_data_mem),               // MMIO 只支持整字访问
        .rdata      (mmio_rdata),
        .sw         (sw),
        .btn        (btn),
        .led        (led),
        .seg_value  (seg_value),
        .exit_valid (exit_valid),
        .exit_code  (exit_code)
    );

    // ---------------- MEM/WB 寄存器 ----------------
    wire [1:0] rsel_mem = !do_load ? RSEL_NONE :
                          dmem_access ? RSEL_DMEM :
                          mmio_access ? RSEL_MMIO : RSEL_NONE;
    wire [1:0] rsel_wb;

    mem_wb_reg u_mem_wb (
        .clk               (clk),
        .rst               (rst),
        .valid_mem         (valid_mem),
        .alu_result_mem    (alu_result_mem),
        .pc_plus4_mem      (pc_plus4_mem),
        .rd_mem            (rd_mem),
        .reg_we_mem        (reg_we_mem),
        .wb_sel_mem        (wb_sel_mem),
        .load_type_mem     (load_type_mem),
        .load_unsigned_mem (load_unsigned_mem),
        .rsel_mem          (rsel_mem),
        .valid_wb          (valid_wb),
        .alu_result_wb     (alu_result_wb),
        .pc_plus4_wb       (pc_plus4_wb),
        .rd_wb             (rd_wb),
        .reg_we_wb         (reg_we_wb),
        .wb_sel_wb         (wb_sel_wb),
        .load_type_wb      (load_type_wb),
        .load_unsigned_wb  (load_unsigned_wb),
        .rsel_wb           (rsel_wb)
    );

    // dmem/mmio 的读数据此时已经对应 WB 中的这条指令
    assign mem_word_wb = (rsel_wb == RSEL_DMEM) ? dmem_rdata :
                         (rsel_wb == RSEL_MMIO) ? mmio_rdata : 32'b0;

    // ---------------- 仿真检查：无效访存 ----------------
`ifndef SYNTHESIS
    always @(posedge clk) begin
        if ((do_store || do_load) && !dmem_access && !mmio_access)
            $display("[mem_stage] 警告 @%0t: PC=%h 无效%s访问 addr=%h type=%b",
                     $time, pc_plus4_mem - 32'd4, do_store ? "写" : "读", addr, load_type_mem);
    end
`endif

endmodule
