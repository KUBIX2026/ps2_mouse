`timescale 1ns/1ps
module TOP_TB;
 parameter integer CLK_MHZ=50;
 reg clk=0; always #(500.0/CLK_MHZ) clk=~clk;
 reg rst_n=0;
 reg ps2_init=0;
 tri1 ps2_clk,ps2_data;
 reg dev_clk_low=0,dev_data_low=0;
 assign ps2_clk=dev_clk_low?1'b0:1'bz;
 assign ps2_data=dev_data_low?1'b0:1'bz;
 wire done;
 wire [7:0] out;
`ifdef POST_SYN
 mouse_post_syn
`else
 TOP
 #(.CLK_MHZ(CLK_MHZ))
`endif
 dut(.clk(clk),.rst_n(rst_n),.PS2_INIT(ps2_init),
     .PS2_CLK(ps2_clk),.PS2_DATA(ps2_data),.PS2_DONE(done),.OUT(out));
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
 always @(negedge clk) if (rst_n && streaming && dut.TX_INIT)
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
 integer before_count, before_pulses;
 begin
  before_count=reports; before_pulses=pulses;
  // El mouse transmite por iniciativa propia. No hay EB ni ACK de paquete.
  dev_send(status); dev_send(dx); dev_send(dy); dev_send(wheel);
  #10000;
  if(last_out!==expected || reports!=before_count+1 || pulses!=before_pulses+1)
    $fatal(1,"OUT=%h esperado=%h reports=%d",last_out,expected,reports);
  $display("PASS TOP OUT=%b HEX=%h DONE=30",expected,expected);
 end endtask
 task setup;
 begin
  // INIT bajo durante mas de 20 ms: el host no debe iniciar escritura.
  repeat (21000*CLK_MHZ) begin @(negedge clk); if(ps2_clk!==1'b1 || ps2_data!==1'b1) $fatal(1,"Bus activo antes de INIT"); end
  ps2_init=1;
  for(k=0;k<9;k=k+1) begin
   dev_recv(cmd); if(cmd!==seq[k]) $fatal(1,"CMD=%h esperado=%h",cmd,seq[k]);
   #100000; dev_send(8'hFA);
   if(k==0) begin #500000; dev_send(8'hAA); dev_send(8'h00); end
   if(k==7) dev_send(8'h03); // F2: identificador adicional tras ACK.
  end
  streaming=1;
  $display("PASS SETUP: FF F3 C8 F3 64 F3 50 F2 F4");
 end endtask
 task idle_check;
 integer before_count;
 begin
   before_count=reports;
   // Sin datos durante mas de los 20 ms del antiguo sondeo.
   repeat (25000*CLK_MHZ) begin
     @(negedge clk);
     if(ps2_clk!==1'b1 || ps2_data!==1'b1 || reports!=before_count)
       $fatal(1,"Actividad inesperada durante reposo del mouse");
   end
   $display("PASS Stream Mode: reposo sin solicitudes ni DONE");
 end endtask
 initial begin
  if ($test$plusargs("VCD")) begin $dumpfile("build/TOP_TB.vcd"); $dumpvars(0,dut); end
  seq[0]=8'hFF; seq[1]=8'hF3; seq[2]=8'hC8;
  seq[3]=8'hF3; seq[4]=8'h64; seq[5]=8'hF3;
  seq[6]=8'h50; seq[7]=8'hF2; seq[8]=8'hF4;
  #1000; rst_n=1;
  setup;
  // Casos individuales: cada bit de salida y retorno a reposo.
  packet(8'h09,8'd0,8'd0,8'd0,8'h01);
  idle_check;
  packet(8'h0A,8'd0,8'd0,8'd0,8'h02);
  // En el limite exacto no hay direccion, para ninguno de los signos.
  packet(8'h08,8'd50,8'd40,8'd0,8'h00);
  packet(8'h38,-8'd50,-8'd40,8'd0,8'h00);
  packet(8'h08,8'd51,8'd0,8'd0,8'h80);
  packet(8'h18,-8'd51,8'd0,8'd0,8'h40);
  packet(8'h08,8'd0,8'd41,8'd0,8'h10);
  packet(8'h28,8'd0,-8'd41,8'd0,8'h20);
  packet(8'h08,8'd0,8'd0,8'd1,8'h08);
  packet(8'h08,8'd0,8'd0,8'hFF,8'h04);
  packet(8'h08,8'd0,8'd0,8'd0,8'h00);
  packet(8'h09,8'd51,8'd0,8'd0,8'h81);
  packet(8'h38,8'hCD,8'hCD,8'hFD,8'h64);
  packet(8'h0A,8'd0,8'd41,8'd1,8'h1A);
  packet(8'h38,8'hFF,8'hCE,8'hFE,8'h24);
  idle_check;
  // Reset externo en mitad de un paquete espontaneo (solo byte de estado).
  dev_send(8'h09);
  if(reports!=15) $fatal(1,"DONE prematuro en paquete incompleto");
  streaming=0; rst_n=0; ps2_init=0; #10000;
  if(out!==8'h00 || ps2_clk!==1'b1 || ps2_data!==1'b1) $fatal(1,"Reset no libera bus o limpia OUT");
  rst_n=1;
  setup;
  packet(8'h08,8'd0,8'd0,8'd0,8'h00);
  if(pulses!=16) $fatal(1,"Pulsos verificados=%0d",pulses);
  $display("PASS TOP: 16 paquetes, 16 pulsos de 30 ciclos, setup tras reset e INIT"); $finish;
 end
 initial begin #900000000; $fatal(1,"TIMEOUT"); end
endmodule
