// Primer 25K: S2 reset; INIT se controla desde C en 0x0049000C.
module soc_mouse_tang_primer_25k(
    input clk, input btn_rst,
    input RXD, output TXD, output LEDS,
    inout mouse_clk, inout mouse_data
);
    reg [15:0] por = 0;
    reg [1:0] reset_sync = 0;
    always @(posedge clk) begin
        if (!(&por)) por <= por + 1'b1;
        reset_sync <= {reset_sync[0], btn_rst};
    end
    wire resetn = (&por) && !reset_sync[1];
    SOC #(.UART_CLK_FREQ(50000000), .MOUSE_ENABLE(1), .MOUSE_CLK_MHZ(50)) soc_0 (
        .clk(clk), .resetn(resetn), .RXD(RXD), .TXD(TXD), .LEDS(LEDS),
        .interrupt_request(1'b0), .data_ps2(1'b1), .clk_ps2(1'b1),
        .mouse_clk(mouse_clk), .mouse_data(mouse_data),
        .LP_CLK(), .LATCH(), .NOE(), .ROW(), .RGB0(), .RGB1()
    );
endmodule
