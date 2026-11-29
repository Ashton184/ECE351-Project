// ============================================================================
// uart_loopback.v - top-level module for milestone 1 (UART echo test)
//
// Behavior: every byte received on rx is sent straight back out on tx.
//
//   rx pin -> uart_rx -> (rx_data, rx_valid) -> loopback capture -> uart_tx -> tx pin
//
// Rules in this loopback:
//   * When rx_valid is high AND tx_busy is low, copy rx_data into tx_data_r
//     and pulse tx_start for one cycle, so the transmitter sends it back.
//   * If a byte arrives while tx_busy is high, it is discarded. Python waits
//     for each echo before sending the next byte, so this should never happen
//     during the test. (A FIFO would be needed for continuous streams.)
//
// This is the top module for the Basys 3 build (see constraints/basys3.xdc).
// ============================================================================

module uart_loopback #(
    parameter CLKS_PER_BIT = 868
)(
    input  wire clk,   // 100 MHz (W5)
    input  wire rst,   // active-high reset (center button)
    input  wire rx,    // serial in from PC (B18)
    output wire tx     // serial out to PC (A18)
);

    // Wires between the receiver and the rest of the loopback
    wire [7:0] rx_data;
    wire       rx_valid;

    // Wires between the transmitter and the rest of the loopback
    wire       tx_busy;

    // Loopback registers that hold the byte and the start request for uart_tx
    reg  [7:0] tx_data_r;   // byte to send back
    reg        tx_start_r;  // one-cycle start request for uart_tx

    // ---- Receiver -----------------------------------------------------------
    uart_rx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) u_rx (
        .clk      (clk),
        .rst      (rst),
        .rx       (rx),
        .rx_data  (rx_data),
        .rx_valid (rx_valid)
    );

    // ---- Loopback control -----------------------------------------------------
    // Decide whether to echo the byte that just arrived.
    always @(posedge clk) begin
        if (rst) begin
            tx_data_r  <= 8'd0;
            tx_start_r <= 1'b0;
        end else begin
            tx_start_r <= 1'b0;   // default: no start request this cycle

            // rx_valid is a one-cycle pulse, so this check happens exactly once
            // per good byte. Capture the byte and start the transmitter,
            // but only if the transmitter is free.
            if (rx_valid && !tx_busy) begin
                tx_data_r  <= rx_data;   // save the byte for echoing
                tx_start_r <= 1'b1;      // ask uart_tx to start (one cycle)
            end
        end
    end

    // ---- Transmitter ----------------------------------------------------------
    uart_tx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) u_tx (
        .clk      (clk),
        .rst      (rst),
        .tx_data  (tx_data_r),
        .tx_start (tx_start_r),
        .tx_busy  (tx_busy),
        .tx       (tx)
    );

endmodule
