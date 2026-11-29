// ============================================================================
// uart_tx.v - 8N1 UART transmitter
//
// Sends one byte when tx_start is pulsed high while tx_busy is low.
// Frame: start bit (0), 8 data bits LSB first, stop bit (1).
// Each bit lasts CLKS_PER_BIT = 868 clock cycles (115200 baud at 100 MHz).
//
// Ports:
//   clk      : 100 MHz system clock (Basys 3 pin W5)
//   rst      : active-high reset
//   tx_data  : byte to send. Latched on the cycle tx_start is accepted.
//   tx_start : pulse high for one cycle to start sending tx_data
//   tx_busy  : high while a frame is being sent. Do not start a new frame then.
//   tx       : serial output to the USB-UART bridge (Basys 3 pin A18)
//
// Design note: the line 'tx' changes only at bit boundaries. It is set in the
// same clock cycle that a bit period ends, so every bit lasts exactly
// CLKS_PER_BIT cycles.
// ============================================================================

module uart_tx #(
    parameter CLKS_PER_BIT = 868
)(
    input  wire       clk,
    input  wire       rst,
    input  wire [7:0] tx_data,
    input  wire       tx_start,
    output reg        tx_busy,
    output reg        tx
);

    // State encoding
    localparam [1:0] S_IDLE  = 2'd0;  // line high, waiting for tx_start
    localparam [1:0] S_START = 2'd1;  // sending the start bit (0)
    localparam [1:0] S_DATA  = 2'd2;  // sending the 8 data bits
    localparam [1:0] S_STOP  = 2'd3;  // sending the stop bit (1)

    reg [1:0] state;
    reg [9:0] clk_cnt;     // counts clock cycles within one bit
    reg [2:0] bit_idx;     // which data bit is on the line, 0..7
    reg [7:0] tx_shift;    // copy of the byte being sent (so tx_data can change)

    always @(posedge clk) begin
        if (rst) begin
            state    <= S_IDLE;
            clk_cnt  <= 10'd0;
            bit_idx  <= 3'd0;
            tx_shift <= 8'd0;
            tx       <= 1'b1;     // idle line is high
            tx_busy  <= 1'b0;
        end else begin
            case (state)

                // -------------------------------------------------------------
                // IDLE: keep the line high. On tx_start, latch the byte and
                // begin the start bit.
                // -------------------------------------------------------------
                S_IDLE: begin
                    tx <= 1'b1;
                    if (tx_start) begin
                        tx_shift <= tx_data;    // keep our own copy of the byte
                        tx       <= 1'b0;       // start bit begins now
                        tx_busy  <= 1'b1;
                        clk_cnt  <= 10'd0;
                        state    <= S_START;
                    end
                end

                // -------------------------------------------------------------
                // START: hold the line low for one full bit (868 cycles).
                // Then put data bit 0 on the line and move to the data state.
                // -------------------------------------------------------------
                S_START: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 10'd0;
                        bit_idx <= 3'd0;
                        tx      <= tx_shift[0];   // first data bit, LSB first
                        state   <= S_DATA;
                    end else begin
                        clk_cnt <= clk_cnt + 10'd1;
                    end
                end

                // -------------------------------------------------------------
                // DATA: each data bit is held for one full bit period. At the
                // end of a period, move to the next bit, or to the stop bit
                // after the eighth.
                // -------------------------------------------------------------
                S_DATA: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 10'd0;
                        if (bit_idx == 3'd7) begin
                            tx    <= 1'b1;        // stop bit
                            state <= S_STOP;
                        end else begin
                            bit_idx <= bit_idx + 3'd1;
                            tx      <= tx_shift[bit_idx + 3'd1];
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 10'd1;
                    end
                end

                // -------------------------------------------------------------
                // STOP: hold the stop bit (line high) for one full bit period.
                // Then the transmitter is free again.
                // -------------------------------------------------------------
                S_STOP: begin
                    tx <= 1'b1;
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 10'd0;
                        tx_busy <= 1'b0;   // ready for the next byte
                        state   <= S_IDLE;
                    end else begin
                        clk_cnt <= clk_cnt + 10'd1;
                    end
                end

                default: state <= S_IDLE;

            endcase
        end
    end

endmodule
