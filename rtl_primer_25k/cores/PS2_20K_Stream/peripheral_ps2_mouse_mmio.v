// Adaptador de control: conserva intactos TOP y el wrapper del ZIP.
module peripheral_ps2_mouse_mmio #(parameter CLK_MHZ=27)(
 input clk, reset, cs, rd, wr,
 input [4:0] addr,
 input [31:0] d_in,
 input [3:0] wmask,
 output [31:0] d_out,
 output done,
 inout data_ps2, clk_ps2
);
 reg ps2_init;
 reg init_selected;
 reg [31:0] init_read;
 wire [31:0] core_dout;
 always @(posedge clk) begin
   if(reset) begin
     ps2_init <= 0;
     init_selected <= 0;
     init_read <= 0;
   end else begin
     if(cs && wr && wmask[0] && addr==5'h0c)
       ps2_init <= d_in[0];
     if(cs) begin
       init_selected <= (addr==5'h0c);
       init_read <= {31'b0,ps2_init};
     end
   end
 end
 assign d_out = init_selected ? init_read : core_dout;
 peripheral_ps2_mouse #(.CLK_MHZ(CLK_MHZ)) core (
   .clk(clk),.reset(reset),.ps2_init(ps2_init),
   .d_in(d_in[15:0]),.cs(cs),.addr(addr),.rd(rd),.wr(wr),
   .d_out(core_dout),.done(done),.data_ps2(data_ps2),.clk_ps2(clk_ps2)
 );
endmodule
