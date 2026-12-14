// Basys3 板级顶层：时钟、复位、输入同步与消抖、数码管扫描，内部例化 CPU 核 cpu_top
//
// 引脚约束见 constr/basys3.xdc，端口名与 Digilent 官方约束文件一致。
//
//   BTNC        CPU 复位（不经过 MMIO）
//   BTNU/D/L/R  经消抖后送 MMIO 的 BTN 寄存器：[3:0] = {BTNR, BTNL, BTND, BTNU}
//   SW[15:0]    经同步后送 MMIO 的 SW 寄存器
//   LED[15:0]   MMIO 的 LED 寄存器
//   数码管       MMIO 的 SEG 寄存器；写过 EXIT 后显示退出码，最右边一位小数点点亮
module basys3_top #(
    parameter      IMEM_INIT_FILE   = "imem.mem",
    parameter      DMEM_INIT_FILE   = "dmem.mem",
    parameter real CLKOUT0_DIVIDE_F = 20.0,       // 100MHz × 10 / 20 = 50MHz
    parameter      DEBOUNCE_CYCLES  = 500_000,    // 50MHz 下 10ms
    parameter      SEG_REFRESH_BITS = 18
) (
    input  wire        clk,         // 100MHz
    input  wire        btnC,
    input  wire        btnU,
    input  wire        btnD,
    input  wire        btnL,
    input  wire        btnR,
    input  wire [15:0] sw,
    output wire [15:0] led,
    output wire [6:0]  seg,
    output wire        dp,
    output wire [3:0]  an
);

    // ---------------- 时钟与复位 ----------------
    wire cpu_clk, locked, rst;

    clk_gen #(.CLKOUT0_DIVIDE_F(CLKOUT0_DIVIDE_F)) u_clk (
        .clk_in  (clk),
        .clk_out (cpu_clk),
        .locked  (locked)
    );

    reset_sync u_rst (
        .clk     (cpu_clk),
        .arst_in (btnC || !locked),
        .rst_out (rst)
    );

    // ---------------- 输入：同步 + 消抖 ----------------
    wire [15:0] sw_sync;
    wire [3:0]  btn_sync, btn_clean;

    sync2 #(.WIDTH(16)) u_sw_sync  (.clk(cpu_clk), .d(sw), .q(sw_sync));
    sync2 #(.WIDTH(4))  u_btn_sync (.clk(cpu_clk), .d({btnR, btnL, btnD, btnU}), .q(btn_sync));

    debounce #(.WIDTH(4), .STABLE_CYCLES(DEBOUNCE_CYCLES)) u_debounce (
        .clk (cpu_clk),
        .rst (rst),
        .in  (btn_sync),
        .out (btn_clean)
    );

    // ---------------- CPU 核 ----------------
    wire [15:0] seg_value;
    wire        exit_valid;
    wire [31:0] exit_code;

    cpu_top #(
        .IMEM_INIT_FILE (IMEM_INIT_FILE),
        .DMEM_INIT_FILE (DMEM_INIT_FILE)
    ) u_cpu (
        .clk        (cpu_clk),
        .rst        (rst),
        .sw         (sw_sync),
        .btn        (btn_clean),
        .led        (led),
        .seg_value  (seg_value),
        .exit_valid (exit_valid),
        .exit_code  (exit_code)
    );

    // ---------------- 数码管 ----------------
    seg7_driver #(.REFRESH_BITS(SEG_REFRESH_BITS)) u_seg (
        .clk   (cpu_clk),
        .rst   (rst),
        .value (seg_value),
        .dp_on ({3'b000, exit_valid}),    // 程序结束后，最右边一位的小数点点亮
        .seg   (seg),
        .dp    (dp),
        .an    (an)
    );

endmodule
