// bw.v - black-and-white threshold: 255 if gray >= threshold, else 0
module bw (
    input  wire [7:0] gray,
    input  wire [7:0] threshold,
    output wire [7:0] bw
);

    assign bw = (gray >= threshold) ? 8'd255 : 8'd0;

endmodule
