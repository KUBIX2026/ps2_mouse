// COUNT ascendente con INC y RST (contadores del diagrama general)
module contador #(parameter W = 3) (
    input              clk,
    input              inc,
    input              rst,
    output reg [W-1:0] q
);
    always @(posedge clk)
        if (rst)      q <= {W{1'b0}};
        else if (inc) q <= q + 1'b1;
endmodule
