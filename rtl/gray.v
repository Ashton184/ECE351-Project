// gray.v - gray = (77R + 150G + 29B) >> 8
// 16-bit sum: max 65,280, so no overflow.
module gray (
    input  wire [7:0] r,
    input  wire [7:0] g,
    input  wire [7:0] b,
    output wire [7:0] gray
);

    wire [15:0] sum = (16'd77 * r) + (16'd150 * g) + (16'd29 * b);

    assign gray = sum[15:8];

endmodule
