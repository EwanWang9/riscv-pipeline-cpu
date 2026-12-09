module rf(
input clk,input rst,input[4:0]radd1,input[4:0]radd2,input[4:0]wadd,input[31:0]w_da,input w_en, output [31:0]r_da1,output[31:0]r_da2);
reg[31:0] regs[0:31];       //定义32个寄存器,也就是寄存器堆；每一个寄存器都是32位
integer i;
always @(posedge clk) begin
    if(rst) for(i=0;i<32;i=i+1)begin
        regs[i]<=32'b0; end 
    else if(w_en&&wadd!=5'b0)
        regs[wadd]<=w_da;
    end
            //向寄存器中写数据
assign r_da1 = (radd1 == 5'b0) ? 32'b0 :
               (!rst && w_en && wadd == radd1) ? w_da :   //寄存器堆中加入内部写回旁路,当读地址和有效的写地址相同时，直接输出即将写入的新数据。
               regs[radd1];

assign r_da2 = (radd2 == 5'b0) ? 32'b0 :
               (!rst && w_en && wadd == radd2) ? w_da :
               regs[radd2];
            //从寄存器中读数据
endmodule