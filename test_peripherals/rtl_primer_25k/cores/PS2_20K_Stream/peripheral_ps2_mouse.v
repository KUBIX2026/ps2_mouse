module peripheral_ps2_mouse #(parameter CLK_MHZ = 50, parameter UMBRAL_XY = 0, parameter UMBRAL_Z = 0)(
  input clk,
  input reset,
  input ps2_init,
  input [15:0] d_in,
  input cs,
  input [4:0] addr,
  input rd,
  input wr,
  output reg [31:0] d_out,
  output wire done,
  inout data_ps2,
  inout clk_ps2
);

  reg [1:0] s;
  wire [7:0] out_RX;
  reg [7:0] result;
  reg [31:0] packet_count;
  reg done_previous;

  always @(*) begin
    if (cs) begin
      case (addr)
        5'h10: s = 2'b01;
        5'h14: s = 2'b10;
        5'h18: s = 2'b11;
        default: s = 2'b00;
      endcase
    end else begin
      s = 2'b00;
    end
  end

  always @(posedge clk) begin
    if (reset) begin
      d_out <= 32'b0;
    end else if (cs) begin
      case (s)
        2'b01: d_out <= {24'b0, result};
        2'b10: d_out <= {31'b0, done};
        2'b11: d_out <= packet_count;
        default: d_out <= 32'b0;
      endcase
    end
  end

  // El OUT interno puede cambiar durante la recepcion de un paquete.
  // Conservar el ultimo paquete completo para sondeo por el CPU.
  always @(posedge clk) begin
    if (reset) begin
      result <= 8'b0;
      packet_count <= 32'b0;
      done_previous <= 1'b0;
    end else begin
      done_previous <= done;
      if (done && !done_previous) begin
        result <= out_RX;
        packet_count <= packet_count + 32'd1;
      end
    end
  end

  TOP #(.CLK_MHZ(CLK_MHZ), .UMBRAL_XY(UMBRAL_XY), .UMBRAL_Z(UMBRAL_Z)) MOUSE (
    .clk(clk), .rst_n(!reset), .PS2_INIT(ps2_init),
    .PS2_DATA(data_ps2), .PS2_CLK(clk_ps2),
    .OUT(out_RX), .PS2_DONE(done)
  );

endmodule
