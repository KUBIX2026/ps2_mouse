`timescale 1ns/1ps
module primer25k_mouse_TB;
 parameter integer CLK_MHZ=50;
 reg clk=0; always #(500.0/CLK_MHZ) clk=~clk;
 reg rst_n=0;
 tri1 ps2_clk,ps2_data;
 reg dev_clk_low=0,dev_data_low=0;
 assign ps2_clk=dev_clk_low?1'b0:1'bz;
 assign ps2_data=dev_data_low?1'b0:1'bz;
 wire done;
 wire [7:0] out;
 wire txd;
 soc_mouse_tang_primer_25k board(.clk(clk), .btn_rst(!rst_n), .RXD(1'b1),
 .TXD(txd), .LEDS(), .mouse_clk(ps2_clk), .mouse_data(ps2_data));
 assign done=board.soc_0.mouse_enabled.mouse_0.done;
 assign out=board.soc_0.mouse_enabled.mouse_0.core.MOUSE.OUT;
 reg [63:0] uart_tail=0;
 reg [7:0] uart_byte;
 integer bit_index;
 integer uart_reports=0;
 integer report_every=0;
 localparam BIT_NS=1000000000.0/57600;
 initial forever begin
   @(negedge txd);
   #(BIT_NS/2);
   if(txd!==0) $fatal(1,"UART start");
   for(bit_index=0;bit_index<8;bit_index=bit_index+1) begin
     #(BIT_NS); uart_byte[bit_index]=txd;
   end
   #(BIT_NS);
   if(txd!==1) $fatal(1,"UART stop");
   uart_tail={uart_tail[55:0],uart_byte};
   if(uart_tail[63:32]==32'h4f55543d && uart_tail[15:0]==16'h0d0a)
     uart_reports=uart_reports+1;
   $write("%c",uart_byte); $fflush();
 end
 function [7:0] hexchar(input [3:0] n);
   hexchar = n<10 ? 8'h30+n : 8'h41+n-10;
 endfunction
 integer pulse_cycles=0, pulses=0;
 // Mide 30 ciclos completos de DONE.
 always @(negedge clk) begin
   if (!rst_n) pulse_cycles=0;
   else if (done) pulse_cycles=pulse_cycles+1;
   else if (pulse_cycles!=0) begin
     if (pulse_cycles!=30) $fatal(1,"DONE duro %0d ciclos",pulse_cycles);
     pulses=pulses+1; pulse_cycles=0;
   end
 end
 integer reports=0;
 reg [7:0] last_out;
 reg streaming=0;
 // OUT se limpia al rearmar MOStoNES: capturarlo cuando DONE sube.
 always @(posedge done) begin
   reports=reports+1;
   last_out=out;
 end
 // Una vez terminado el setup, el host no debe iniciar otra escritura.
 always @(negedge clk) if (rst_n && streaming && board.soc_0.mouse_enabled.mouse_0.core.MOUSE.TX_INIT)
   $fatal(1,"TX_INIT inesperado en Stream Mode");
    // ---------- mouse -> host ----------
    task send_bit(input v);
        begin
            dev_data_low = ~v;  #20000;
            dev_clk_low  = 1;   #40000;
            dev_clk_low  = 0;   #20000;           // periodo 80 us
        end
    endtask

    task dev_send(input [7:0] b);
        integer i;
        begin
            // Sin pausa extra entre tramas: prueba rearme rapido de RX.
            send_bit(0);
            for (i = 0; i < 8; i = i + 1) send_bit(b[i]);
            send_bit(~^b);
            send_bit(1);
            dev_data_low = 0;
        end
    endtask

    // ---------- host -> mouse ----------
    task dev_recv(output [7:0] b);
        integer i;
        reg [7:0] r;
        reg       par, stp;
        begin
            r = 0;
            wait (ps2_clk == 0 && dev_clk_low == 0);   // host inhibe la linea
            @(posedge ps2_clk);                        // host libera CLK (DATA=0 -> start)
            #10000;
            for (i = 0; i < 10; i = i + 1) begin       // 8 datos + paridad + stop
                dev_clk_low = 1; #40000;
                if (i < 8)       r[i] = ps2_data;
                else if (i == 8) par  = ps2_data;
                else             stp  = ps2_data;
                dev_clk_low = 0;
                if (i < 9) #40000;
            end
            #20000;                                    // ACK como un mouse real: DATA a 0
            dev_data_low = 1; #20000;                  // ~20 us despues del stop y luego
            dev_clk_low  = 1; #40000;                  // un pulso de reloj
            dev_clk_low  = 0; #10000;
            dev_data_low = 0;
            b = r;
            if (par !== ~^r || stp !== 1'b1) $fatal(1,"Paridad/stop incorrectos");
        end
    endtask

 reg [7:0] seq[0:8]; reg [7:0] cmd; integer k;
 task packet(input [7:0] status,dx,dy,wheel,expected);
 integer before_count, before_pulses, before_uart, expected_lines;
 begin
  before_count=reports; before_pulses=pulses; before_uart=uart_reports;
  // El mouse transmite por iniciativa propia. No hay EB ni ACK de paquete.
  dev_send(status); dev_send(dx); dev_send(dy); if (!$test$plusargs("BASIC")) dev_send(wheel);
  #10000;
  if(last_out!==expected || reports!=before_count+1 || pulses!=before_pulses+1)
    $fatal(1,"OUT=%h esperado=%h reports=%d",last_out,expected,reports);
  if(board.soc_0.mouse_enabled.mouse_0.core.packet_count!==reports)
    $fatal(1,"El contador MMIO no coincide con %0d paquetes",reports);
  #2500000;
  expected_lines = report_every == 0 ? 1 : (reports % report_every == 0 ? 1 : 0);
  if(uart_reports != before_uart + expected_lines)
    $fatal(1,"Paquete %0d: lineas nuevas=%0d, esperadas=%0d",
           reports,uart_reports-before_uart,expected_lines);
  if(expected_lines && uart_tail!=={32'h4f55543d,hexchar(expected[7:4]),hexchar(expected[3:0]),16'h0d0a})
    $fatal(1,"UART no reporta OUT=%h: %h",expected,uart_tail);
 end endtask
 task setup;
 begin
  // El programa C es el unico origen de INIT. No forzar el bus.
  while(board.soc_0.mouse_enabled.mouse_0.ps2_init!==1'b1) begin
    @(negedge clk);
    if(ps2_clk!==1 || ps2_data!==1) $fatal(1,"Bus activo antes del INIT de C");
  end
  for(k=0;k<9;k=k+1) begin
   dev_recv(cmd); if(cmd!==seq[k]) $fatal(1,"CMD=%h esperado=%h",cmd,seq[k]);
   #100000; dev_send(8'hFA);
   if(k==0) begin #500000; dev_send(8'hAA); dev_send(8'h00); end
   if(k==7) dev_send($test$plusargs("BASIC") ? 8'h00 : 8'h03); // F2: identificador adicional tras ACK.
  end
  streaming=1;
  $display("PASS SETUP: FF F3 C8 F3 64 F3 50 F2 F4");
 end endtask
 task idle_check;
 integer before_count, before_uart;
 begin
   before_count=reports; before_uart=uart_reports;
   // Sin datos durante mas de los 20 ms del antiguo sondeo.
   repeat (25000*CLK_MHZ) begin
     @(negedge clk);
     if(ps2_clk!==1'b1 || ps2_data!==1'b1 || reports!=before_count || uart_reports!=before_uart)
       $fatal(1,"Actividad inesperada durante reposo del mouse");
   end
   $display("PASS Stream Mode: reposo sin solicitudes, DONE ni lineas OUT");
 end endtask
 initial begin
  if ($test$plusargs("VCD")) begin $dumpfile("primer25k_mouse.vcd"); $dumpvars(0,board); end
  if ($value$plusargs("MOUSE_REPORT_EVERY=%d",report_every)) begin end
  seq[0]=8'hFF; seq[1]=8'hF3; seq[2]=8'hC8;
  seq[3]=8'hF3; seq[4]=8'h64; seq[5]=8'hF3;
  seq[6]=8'h50; seq[7]=8'hF2; seq[8]=8'hF4;
  #1000; rst_n=1;
  if ($test$plusargs("BAD_ACK")) begin
    dev_recv(cmd);
    if (cmd !== 8'hff) $fatal(1,"Primer comando");
    #100000; dev_send(8'h08); // Residuo de movimiento al reiniciar el host.
  end
  setup;
  if (report_every == 0) begin
    packet(8'h09,8'd0,8'd0,8'd0,8'h01);
    packet(8'h09,8'd81,8'd0,8'd0,8'h81);
    packet(8'h08,8'd0,8'd0,8'd0,8'h00);
    if(pulses!=3) $fatal(1,"Pulsos CPU=%0d",pulses);
    $display("PASS CPU + C + UART: OUT=01/81/00");
  end else begin
    if(uart_reports!=0) $fatal(1,"Linea OUT antes del primer paquete");
    repeat (30) packet(8'h09,8'd0,8'd0,8'd0,8'h01);
    if(uart_reports!=30/report_every)
      $fatal(1,"N=%0d: lineas=%0d, esperadas=%0d",report_every,uart_reports,30/report_every);
    $display("PASS N=%0d: 30 paquetes identicos, %0d lineas OUT",report_every,uart_reports);
  end
  idle_check;
  rst_n=0;
  repeat (5) @(negedge clk);
  if(board.soc_0.mouse_enabled.mouse_0.core.packet_count!==32'd0)
    $fatal(1,"El contador MMIO no vuelve a cero con reset");
  $finish;
 end
 initial begin #900000000; $fatal(1,"TIMEOUT"); end
endmodule
