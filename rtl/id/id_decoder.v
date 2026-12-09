module decoder (
  input wire [31:0] instr,

  output reg reg_we, // WB模块使能信号，即允许该指令最终写回寄存器

  // ALU的输入选择信号，规定第二操作数选择什么
  // 0：第二操作数取第二寄存器；1：取立即数
  output reg alu_src_imm,

  output reg [3:0] alu_op, // 告诉 ALU 做哪种运算
  output reg mem_write,   //是否写内存RAM或外部输出接口
  output reg mem_read,    //是否读内存RAM或外部输入接口

  //区分取数/存数时的数据长度，即lw/lh/lb,sb/sh/sw 的区分
  output reg [1:0] load_type,

  //区分取数/存数时高位拓展类型，即lh/lhu,lb/lbu 等等的区分
  //0：符号拓展；1：零拓展
  output reg load_unsigned,

  //写回数据取什么的选择
  //（“写回”：指将ALU 运算结果/内存读出的数据/返回地址写入到目标寄存器）
  output reg [1:0] wb_sel,

  output reg branch,            // 当前是否为条件分支指令
  output reg [2:0] branch_type, // 指定比较条件，沿用 funct3 编码
  output reg jal,               // 当前指令是 JAL(无条件跳转)
  output reg jalr,              // 当前指令是 JALR

  // ALU的输入选择信号，规定第二操作数选择什么
  // 0：第一操作数取 r_da1；1：取本条指令的 PC
  //（用于PC相对加载上位立即数指令 AUIPC）
  output reg alu_src_pc,

  output reg fence,  // 当前是 FENCE，请求访存顺序处理
  output reg ecall,  // 当前是 ECALL，请求环境调用处理
  output reg ebreak, // 当前是 EBREAK，请求断点处理
  output reg illegal // 1：当前译码器不支持该指令
);

  // 这些 ALU 编码由我们自己约定，ALU 模块必须使用相同约定
  localparam ALU_ADD    = 4'd0,
             ALU_SUB    = 4'd1,
             ALU_AND    = 4'd2,
             ALU_OR     = 4'd3,
             ALU_XOR    = 4'd4,
             ALU_SLL    = 4'd5,
             ALU_SRL    = 4'd6,
             ALU_SRA    = 4'd7,
             ALU_SLT    = 4'd8,
             ALU_SLTU   = 4'd9,
             ALU_PASS_B = 4'd10, // 直接输出第二操作数

             //这里约定lw/lh/lb,sb/sh/sw对应编码
             W = 2'b00,
             H = 2'b01,
             B = 2'b10,

             //写回数据取自方式的编码 [1:0]wb_sel
             WB_ALU = 2'b00, //写回数据取 ALU结果
             WB_RAM = 2'b01, //写回数据取 内存RAM或外部输入接口 相应地址的存储值
             WB_PC4 = 2'b10; //写回数据取 PC+4

  wire [6:0] opcode = instr[6:0];
  wire [2:0] funct3 = instr[14:12];
  wire [6:0] funct7 = instr[31:25];

  always @(*) begin
    // 先给默认值：保证每条组合逻辑路径都有赋值
    reg_we        = 1'b0;
    alu_src_imm   = 1'b0;
    alu_op        = ALU_ADD;
    illegal       = 1'b1;
    load_unsigned = 0;
    load_type     = W;
    mem_read      = 0;
    mem_write     = 0;
    wb_sel        = WB_ALU;
    branch        = 0;
    branch_type   = 3'b000;
    jal           = 0;
    jalr          = 0;
    alu_src_pc    = 0;
    fence         = 1'b0;
    ecall         = 1'b0;
    ebreak        = 1'b0;

    case (opcode)

      7'b0110011: begin // 寄存器运算类
        case (funct3)
          3'b000: begin
            case (funct7)
              7'b0000000: begin // ADD
                reg_we      = 1'b1;
                alu_src_imm = 1'b0;
                alu_op      = ALU_ADD;
                illegal     = 1'b0;
              end

              7'b0100000: begin // SUB
                reg_we      = 1'b1;
                alu_src_imm = 1'b0;
                alu_op      = ALU_SUB;
                illegal     = 1'b0;
              end

              default: begin end
            endcase
          end

          3'b001: begin
            case (funct7)
              7'b0000000: begin // SLL：逻辑左移
                reg_we      = 1'b1;
                alu_src_imm = 1'b0;
                alu_op      = ALU_SLL;
                illegal     = 1'b0;
              end

              default: begin end
            endcase
          end

          3'b010: begin
            case (funct7)
              7'b0000000: begin // SLT：有符号小于比较
                reg_we      = 1'b1;
                alu_src_imm = 1'b0;
                alu_op      = ALU_SLT;
                illegal     = 1'b0;
              end

              default: begin end
            endcase
          end

          3'b011: begin
            case (funct7)
              7'b0000000: begin // SLTU：无符号小于比较
                reg_we      = 1'b1;
                alu_src_imm = 1'b0;
                alu_op      = ALU_SLTU;
                illegal     = 1'b0;
              end

              default: begin end
            endcase
          end

          3'b100: begin
            case (funct7)
              7'b0000000: begin // XOR：按位异或
                reg_we      = 1'b1;
                alu_src_imm = 1'b0;
                alu_op      = ALU_XOR;
                illegal     = 1'b0;
              end

              default: begin end
            endcase
          end

          3'b101: begin
            case (funct7)
              7'b0000000: begin // SRL：逻辑右移
                reg_we      = 1'b1;
                alu_src_imm = 1'b0;
                alu_op      = ALU_SRL;
                illegal     = 1'b0;
              end

              7'b0100000: begin // SRA：算术右移
                reg_we      = 1'b1;
                alu_src_imm = 1'b0;
                alu_op      = ALU_SRA;
                illegal     = 1'b0;
              end

              default: begin end
            endcase
          end

          3'b110: begin
            case (funct7)
              7'b0000000: begin // OR：按位或
                reg_we      = 1'b1;
                alu_src_imm = 1'b0;
                alu_op      = ALU_OR;
                illegal     = 1'b0;
              end

              default: begin end
            endcase
          end

          3'b111: begin
            case (funct7)
              7'b0000000: begin // AND：按位与
                reg_we      = 1'b1;
                alu_src_imm = 1'b0;
                alu_op      = ALU_AND;
                illegal     = 1'b0;
              end

              default: begin end
            endcase
          end

          default: begin end
        endcase
      end

      7'b0010011: begin // 立即数运算类
        case (funct3)
          3'b000: begin // ADDI
            reg_we      = 1'b1;
            alu_src_imm = 1'b1;
            alu_op      = ALU_ADD;
            illegal     = 1'b0;
          end

          3'b010: begin // SLTI：有符号小于比较
            reg_we      = 1'b1;
            alu_src_imm = 1'b1;
            alu_op      = ALU_SLT;
            illegal     = 1'b0;
          end

          3'b011: begin // SLTIU：无符号小于比较
            reg_we      = 1'b1;
            alu_src_imm = 1'b1;
            alu_op      = ALU_SLTU;
            illegal     = 1'b0;
          end

          3'b100: begin // XORI：按位异或
            reg_we      = 1'b1;
            alu_src_imm = 1'b1;
            alu_op      = ALU_XOR;
            illegal     = 1'b0;
          end

          3'b110: begin // ORI：按位或
            reg_we      = 1'b1;
            alu_src_imm = 1'b1;
            alu_op      = ALU_OR;
            illegal     = 1'b0;
          end

          3'b111: begin // ANDI：按位与
            reg_we      = 1'b1;
            alu_src_imm = 1'b1;
            alu_op      = ALU_AND;
            illegal     = 1'b0;
          end

          3'b001: begin
            case (funct7)
              7'b0000000: begin // SLLI：逻辑左移
                reg_we      = 1'b1;
                alu_src_imm = 1'b1;
                alu_op      = ALU_SLL;
                illegal     = 1'b0;
              end

              default: begin end
            endcase
          end

          3'b101: begin
            case (funct7)
              7'b0000000: begin // SRLI：逻辑右移
                reg_we      = 1'b1;
                alu_src_imm = 1'b1;
                alu_op      = ALU_SRL;
                illegal     = 1'b0;
              end

              7'b0100000: begin // SRAI：算术右移
                reg_we      = 1'b1;
                alu_src_imm = 1'b1;
                alu_op      = ALU_SRA;
                illegal     = 1'b0;
              end

              default: begin end
            endcase
          end

          default: begin end
        endcase
      end

      7'b0000011: begin // 读内存类
        case (funct3)
          3'b000: begin // LB：读字节，符号扩展
            reg_we        = 1;
            alu_src_imm   = 1;
            alu_op        = ALU_ADD;
            mem_read      = 1;
            load_unsigned = 0;
            load_type     = B;
            wb_sel        = WB_RAM;
            illegal       = 1'b0;
          end

          3'b001: begin // LH：读半字，符号扩展
            reg_we        = 1;
            alu_src_imm   = 1;
            alu_op        = ALU_ADD;
            mem_read      = 1;
            load_unsigned = 0;
            load_type     = H;
            wb_sel        = WB_RAM;
            illegal       = 1'b0;
          end

          3'b010: begin
            reg_we      = 1;       //最后写回使能
            alu_src_imm = 1;       //第二操作数取立即数
            alu_op      = ALU_ADD; //ALU进行加法操作（第一寄存器的值+立即数）
            mem_read    = 1;       //允许读内存RAM(或外部输入接口)
            //lw不需任何拓展，故此处不写load_unsigned
            load_type   = W;       //读全字
            wb_sel      = WB_RAM; //写回数据取于 内存RAM(或外部输入接口) 相应地址的数据
            illegal     = 1'b0;    // 当前指令受支持
          end // LW：读字

          3'b100: begin // LBU：读字节，零扩展
            reg_we        = 1;
            alu_src_imm   = 1;
            alu_op        = ALU_ADD;
            mem_read      = 1;
            load_unsigned = 1;
            load_type     = B;
            wb_sel        = WB_RAM;
            illegal       = 1'b0;
          end

          3'b101: begin // LHU：读半字，零扩展
            reg_we        = 1;
            alu_src_imm   = 1;
            alu_op        = ALU_ADD;
            mem_read      = 1;
            load_unsigned = 1;
            load_type     = H;
            wb_sel        = WB_RAM;
            illegal       = 1'b0;
          end

          default: begin end
        endcase
      end

      7'b0100011: begin // 写内存类
        case (funct3)
          3'b000: begin // SB：写字节
            reg_we      = 0;       // 不写回寄存器
            alu_src_imm = 1;
            alu_op      = ALU_ADD; // 计算访存地址
            mem_read    = 0;
            mem_write   = 1;       // 允许写 RAM 或外部输出接口
            load_type   = B;
            illegal     = 1'b0;
            // load_unsigned、wb_sel 保持默认值，不影响本指令
          end

          3'b001: begin // SH：写半字
            reg_we      = 0;
            alu_src_imm = 1;
            alu_op      = ALU_ADD;
            mem_read    = 0;
            mem_write   = 1;
            load_type   = H;
            illegal     = 1'b0;
            // load_unsigned、wb_sel 保持默认值，不影响本指令
          end

          3'b010: begin // SW：写字
            reg_we      = 0;
            alu_src_imm = 1;
            alu_op      = ALU_ADD;
            mem_read    = 0;
            mem_write   = 1;
            load_type   = W;
            illegal     = 1'b0;
            // load_unsigned、wb_sel 保持默认值，不影响本指令
          end

          default: begin end
        endcase
      end

      7'b1100011: begin // 条件分支类
        case (funct3)
          3'b000: begin // BEQ：相等则跳转
            reg_we      = 0;
            mem_read    = 1'b0;
            mem_write   = 1'b0;
            branch      = 1;
            branch_type = 3'b000;
            illegal     = 1'b0;
          end

          3'b001: begin // BNE：不等则跳转
            reg_we      = 0;
            mem_read    = 1'b0;
            mem_write   = 1'b0;
            branch      = 1;
            branch_type = 3'b001;
            illegal     = 1'b0;
          end

          3'b100: begin // BLT：有符号小于则跳转
            reg_we      = 0;
            mem_read    = 1'b0;
            mem_write   = 1'b0;
            branch      = 1;
            branch_type = 3'b100;
            illegal     = 1'b0;
          end

          3'b101: begin // BGE：有符号大于等于则跳转
            reg_we      = 0;
            mem_read    = 1'b0;
            mem_write   = 1'b0;
            branch      = 1;
            branch_type = 3'b101;
            illegal     = 1'b0;
          end

          3'b110: begin // BLTU：无符号小于则跳转
            reg_we      = 0;
            mem_read    = 1'b0;
            mem_write   = 1'b0;
            branch      = 1;
            branch_type = 3'b110;
            illegal     = 1'b0;
          end

          3'b111: begin // BGEU：无符号大于等于则跳转
            reg_we      = 0;
            mem_read    = 1'b0;
            mem_write   = 1'b0;
            branch      = 1;
            branch_type = 3'b111;
            illegal     = 1'b0;
          end

          default: begin end // 保持 branch=0、illegal=1
        endcase
      end

      7'b1101111: begin // JAL：PC 相对跳转并保存返回地址
        jal     = 1'b1;   // 请求无条件跳转
        reg_we  = 1'b1;   // 允许向 rd 写回返回地址
        wb_sel  = WB_PC4; // 写回本条指令的 PC+4
        illegal = 1'b0;
      end

      7'b1100111: begin // JALR：寄存器间接跳转并保存返回地址
        case (funct3)
          3'b000: begin
            jalr        = 1'b1;   // 请求无条件跳转
            reg_we      = 1'b1;   // 允许向 rd 写回返回地址
            wb_sel      = WB_PC4; // 写回本条指令的 PC+4
            alu_src_imm = 1'b1;   // ALU 第二操作数取立即数
            alu_op      = ALU_ADD; // 计算 rs1 数据加偏移量
            illegal     = 1'b0;
          end

          default: begin end
        endcase
      end

      7'b0110111: begin // LUI：加载高位立即数
        reg_we      = 1'b1;       // 允许写入 rd
        alu_src_imm = 1'b1;       // 第二操作数选择 imm_gen 生成的立即数
        alu_op      = ALU_PASS_B; // ALU执行直接输出第二操作数的功能
        wb_sel      = WB_ALU;     //写回选择ALU的运算结果
        illegal     = 1'b0;
      end

      7'b0010111: begin // AUIPC：PC 加高位立即数
        reg_we      = 1'b1;   // 允许写入 rd
        alu_src_pc  = 1'b1;   // 第一操作数选择 pc (而非寄存器堆中的r_da1)
        alu_src_imm = 1'b1;   // 第二操作数选择 imm_gen 生成的立即数
        alu_op      = ALU_ADD;
        wb_sel      = WB_ALU; //写回选择ALU的运算结果
        illegal     = 1'b0;
      end

      7'b0001111: begin // 内存顺序类
        case (funct3)
          3'b000: begin // FENCE
            fence   = 1'b1;
            illegal = 1'b0;
            // 是否等待访存完成，由后续控制逻辑决定
          end

          default: begin end
        endcase
      end

      7'b1110011: begin // 系统指令类
        case (funct3)
          3'b000: begin
            // ECALL、EBREAK 的 rs1 和 rd 编码必须为 0
            if ((instr[19:15] == 5'b00000) &&
                (instr[11:7]  == 5'b00000)) begin
              case (instr[31:20])
                12'h000: begin // ECALL
                  ecall   = 1'b1;
                  illegal = 1'b0;
                end

                12'h001: begin // EBREAK
                  ebreak  = 1'b1;
                  illegal = 1'b0;
                end

                default: begin end
              endcase
            end
          end

          default: begin end
        endcase
      end

    endcase
  end

endmodule