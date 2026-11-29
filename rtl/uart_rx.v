// ============================================================================
// uart_rx.v - 8N1 UART receiver
//
// Frame format (8N1): 1 start bit (0), 8 data bits (LSB first), 1 stop bit (1).
// At 100 MHz and 115200 baud, each bit lasts CLKS_PER_BIT = 868 clock cycles.
//
// Timing plan (matches the design agreed in progress notes):
//   1. IDLE:  watch the (synchronized) RX line for a falling edge = start bit.
//   2. START: wait HALF_BIT (434) cycles to reach the middle of the start bit,
//             then confirm RX is still 0. If not, it was a glitch -> IDLE.
//   3. DATA:  sample each of the 8 data bits in the middle of its bit period
//             (868 cycles apart), storing them LSB first.
//   4. STOP:  sample the middle of the stop bit. If it is 1, the byte is good:
//             pulse rx_valid for ONE clock cycle. If it is 0, it is a framing
//             error: throw the byte away and do not pulse rx_valid.
//
// Ports:
//   clk      : 100 MHz system clock (Basys 3 pin W5)
//   rst      : active-high reset (center button)
//   rx       : serial input from the USB-UART bridge (Basys 3 pin B18)
//   rx_data  : the most recent good byte, valid while rx_valid is high
//   rx_valid : one-clock-cycle pulse when rx_data holds a new good byte
// ============================================================================

module uart_rx #(
    // Clock cycles per UART bit = clock frequency / baud rate.
    // 100,000,000 / 115,200 = 868.05 -> round to 868 (error ~0.0064%).
    parameter CLKS_PER_BIT = 868
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       rx,
    output reg  [7:0] rx_data,
    output reg        rx_valid
);

    // Half a bit period: the middle of the start bit. 868 / 2 = 434 cycles.
    localparam HALF_BIT = CLKS_PER_BIT / 2;

    // State encoding for the receiver's small state machine.
    localparam [1:0] S_IDLE  = 2'd0;  // waiting for a start bit
    localparam [1:0] S_START = 2'd1;  // checking the start bit's middle
    localparam [1:0] S_DATA  = 2'd2;  // sampling the 8 data bits
    localparam [1:0] S_STOP  = 2'd3;  // checking the stop bit

    reg [1:0] state;      // current state
    reg [9:0] clk_cnt;    // counts clock cycles inside one bit (10 bits: max 1023 > 867)
    reg [2:0] bit_idx;    // which data bit we are on, 0..7
    reg [7:0] rx_shift;   // collects data bits as they arrive (LSB first)

    // -------------------------------------------------------------------------
    // Input synchronizer: two flip-flops in series.
    // Python can change the RX line at any moment, so it may change right when
    // a flip-flop samples it. That can leave the flip-flop briefly unstable
    // (metastability). The first flop may go unstable, but it has a full clock
    // period to settle before the second flop reads it.
    // rx_sync is the only signal the rest of this module uses.
    // -------------------------------------------------------------------------
    reg rx_meta;   // first flop: may be metastable
    reg rx_sync;   // second flop: safe to use

    always @(posedge clk) begin
        rx_meta <= rx;
        rx_sync <= rx_meta;
    end

    // -------------------------------------------------------------------------
    // Receiver state machine
    // -------------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            state    <= S_IDLE;
            clk_cnt  <= 10'd0;
            bit_idx  <= 3'd0;
            rx_shift <= 8'd0;
            rx_data  <= 8'd0;
            rx_valid <= 1'b0;
        end else begin
            // rx_valid must be a ONE-cycle pulse. Clear it every cycle;
            // it is set to 1 again below only on the cycle a good byte completes.
            rx_valid <= 1'b0;

            case (state)

                // -------------------------------------------------------------
                // IDLE: the line sits high (1) between bytes.
                // A falling edge (line now 0) means a start bit has begun.
                // -------------------------------------------------------------
                S_IDLE: begin
                    clk_cnt <= 10'd0;
                    bit_idx <= 3'd0;
                    if (rx_sync == 1'b0) begin
                        state <= S_START;   // start bit detected
                    end
                end

                // -------------------------------------------------------------
                // START: count to the middle of the start bit (434 cycles).
                // The count runs 0..433, which is exactly 434 clock cycles.
                // -------------------------------------------------------------
                S_START: begin
                    if (clk_cnt == HALF_BIT - 1) begin
                        clk_cnt <= 10'd0;
                        if (rx_sync == 1'b0) begin
                            // Still 0 in the middle: a real start bit.
                            // Next, wait a full bit (868 cycles) to reach bit 0.
                            state <= S_DATA;
                        end else begin
                            // Back to 1: it was a short glitch, not a start bit.
                            state <= S_IDLE;
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 10'd1;
                    end
                end

                // -------------------------------------------------------------
                // DATA: sample each data bit in its middle, 868 cycles apart.
                // The first sample happens 868 cycles after the start-bit check,
                // so it lands 434 + 868 = 1302 cycles after the falling edge.
                // Bits are stored LSB first: rx_shift[0] is the first bit sent.
                // -------------------------------------------------------------
                S_DATA: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 10'd0;
                        rx_shift[bit_idx] <= rx_sync;   // store this data bit
                        if (bit_idx == 3'd7) begin
                            state <= S_STOP;            // that was the last data bit
                        end else begin
                            bit_idx <= bit_idx + 3'd1;  // move to the next bit
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 10'd1;
                    end
                end

                // -------------------------------------------------------------
                // STOP: wait one bit, then check the stop bit in its middle.
                // A valid stop bit is 1. A 0 here is a framing error.
                // -------------------------------------------------------------
                S_STOP: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 10'd0;
                        state   <= S_IDLE;          // ready for the next byte
                        if (rx_sync == 1'b1) begin
                            // Good byte: copy it out and pulse rx_valid once.
                            rx_data  <= rx_shift;
                            rx_valid <= 1'b1;
                        end
                        // else: framing error. Byte is discarded, no pulse.
                    end else begin
                        clk_cnt <= clk_cnt + 10'd1;
                    end
                end

                default: state <= S_IDLE;   // safety net for unused states

            endcase
        end
    end

endmodule
