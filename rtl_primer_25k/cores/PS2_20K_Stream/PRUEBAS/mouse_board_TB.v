`timescale 1ns/1ps
module mouse_board_TB;
 reg clk=0; always #18.519 clk=~clk;
 reg btn_rst=0;
 tri1 mouse_clk,mouse_data;
 wire TXD,LEDS;
 soc_mouse_tang_nano_20k dut(.clk(clk),.btn_rst(btn_rst),
 .RXD(1'b1),.TXD(TXD),.LEDS(LEDS),.mouse_clk(mouse_clk),.mouse_data(mouse_data));
 initial begin
   repeat(10) @(negedge clk);
   if(dut.resetn!==0) $fatal(1,"POR no mantiene reset");
   repeat(65540) @(negedge clk);
   if(dut.resetn!==1 || dut.soc_0.mouse_enabled.mouse_0.ps2_init!==0) $fatal(1,"POR/INIT externo");
   if(mouse_clk!==1 || mouse_data!==1) $fatal(1,"Bus activo sin INIT");
   btn_rst=1;
   repeat(5) @(negedge clk);
   if(dut.resetn!==0 || dut.soc_0.mouse_enabled.mouse_0.ps2_init!==0) $fatal(1,"S1 no bloquea INIT");
   btn_rst=0;
   repeat(5) @(negedge clk);
   if(dut.resetn!==1 || dut.soc_0.mouse_enabled.mouse_0.ps2_init!==0) $fatal(1,"Liberacion de reset");
   $display("PASS BOARD: POR, S1 reset, INIT MMIO en reset y bus liberado");$finish;
 end
 initial begin #4000000;$fatal(1,"TIMEOUT board");end
endmodule
