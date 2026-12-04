// top.v - frame FSM: grayscale + switch-controlled black-and-white
// Protocol: 0xAA 0x55, then R,G,B per pixel -> one result byte per pixel.
// SW15 = mode (0 gray, 1 B/W), SW7:SW0 = threshold. Switches are latched at
// each frame header. 500 ms receive timeout returns to header search.
module top #(
    parameter CLKS_PER_BIT = 868,          // 100 MHz / 115200 baud
    parameter NUM_PIXELS   = 4096,         // 64 x 64
    parameter TIMEOUT_CLKS = 50_000_000    // 500 ms
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        rx,
    output wire        tx,
    input  wire        sw_mode,   // SW15
    input  wire [7:0]  sw_thr,    // SW7:SW0
    output wire        led_mode,  // LD15
    output wire [7:0]  led_thr    // LD7:LD0
);

    localparam [2:0] S_SYNC1 = 3'd0;
    localparam [2:0] S_SYNC2 = 3'd1;
    localparam [2:0] S_RX_R  = 3'd2;
    localparam [2:0] S_RX_G  = 3'd3;
    localparam [2:0] S_RX_B  = 3'd4;
    localparam [2:0] S_SEND  = 3'd5;

    localparam [7:0] HDR1 = 8'hAA;
    localparam [7:0] HDR2 = 8'h55;

    // UART
    wire [7:0] rx_data;
    wire       rx_valid;
    reg  [7:0] tx_data_r;
    reg        tx_start_r;
    wire       tx_busy;

    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx (
        .clk(clk), .rst(rst), .rx(rx), .rx_data(rx_data), .rx_valid(rx_valid)
    );

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (
        .clk(clk), .rst(rst), .tx_data(tx_data_r), .tx_start(tx_start_r),
        .tx_busy(tx_busy), .tx(tx)
    );

    // Switch synchronizers
    reg       mode_meta, mode_sync;
    reg [7:0] thr_meta,  thr_sync;

    always @(posedge clk) begin
        mode_meta <= sw_mode;
        mode_sync <= mode_meta;
        thr_meta  <= sw_thr;
        thr_sync  <= thr_meta;
    end

    // Settings used for the current frame
    reg       mode_r;
    reg [7:0] thr_r;

    assign led_mode = mode_r;
    assign led_thr  = thr_r;

    // Pixel processing
    reg  [7:0] r_r, g_r, b_r;
    wire [7:0] gray_val;
    wire [7:0] bw_val;

    gray u_gray (.r(r_r), .g(g_r), .b(b_r), .gray(gray_val));
    bw   u_bw   (.gray(gray_val), .threshold(thr_r), .bw(bw_val));

    wire [7:0] result = mode_r ? bw_val : gray_val;

    // Frame FSM
    reg [2:0]  state;
    reg [12:0] pixel_cnt;
    reg        sent;       // start pulse already issued in SEND
    reg [25:0] idle_cnt;

    always @(posedge clk) begin
        if (rst) begin
            state      <= S_SYNC1;
            pixel_cnt  <= 13'd0;
            sent       <= 1'b0;
            idle_cnt   <= 26'd0;
            r_r        <= 8'd0;
            g_r        <= 8'd0;
            b_r        <= 8'd0;
            tx_data_r  <= 8'd0;
            tx_start_r <= 1'b0;
            mode_r     <= 1'b0;
            thr_r      <= 8'd0;
        end else begin
            tx_start_r <= 1'b0;

            // Timeout while waiting for bytes mid-frame
            if (rx_valid || state == S_SYNC1 || state == S_SEND) begin
                idle_cnt <= 26'd0;
            end else if (idle_cnt == TIMEOUT_CLKS - 1) begin
                idle_cnt <= 26'd0;
                state    <= S_SYNC1;
            end else begin
                idle_cnt <= idle_cnt + 26'd1;
            end

            case (state)
                S_SYNC1: begin
                    pixel_cnt <= 13'd0;
                    if (rx_valid && rx_data == HDR1)
                        state <= S_SYNC2;
                end

                S_SYNC2: begin
                    if (rx_valid) begin
                        if (rx_data == HDR2) begin
                            mode_r    <= mode_sync;   // latch switches
                            thr_r     <= thr_sync;
                            pixel_cnt <= 13'd0;
                            state     <= S_RX_R;
                        end else if (rx_data != HDR1) begin
                            state <= S_SYNC1;
                        end
                    end
                end

                S_RX_R: if (rx_valid) begin r_r <= rx_data; state <= S_RX_G; end
                S_RX_G: if (rx_valid) begin g_r <= rx_data; state <= S_RX_B; end

                S_RX_B: if (rx_valid) begin
                    b_r   <= rx_data;
                    sent  <= 1'b0;
                    state <= S_SEND;
                end

                // Start TX once, then wait until it finishes
                S_SEND: begin
                    if (!sent) begin
                        if (!tx_busy) begin
                            tx_data_r  <= result;
                            tx_start_r <= 1'b1;
                            sent       <= 1'b1;
                        end
                    end else if (!tx_start_r && !tx_busy) begin
                        if (pixel_cnt == NUM_PIXELS - 1) begin
                            pixel_cnt <= 13'd0;
                            state     <= S_SYNC1;
                        end else begin
                            pixel_cnt <= pixel_cnt + 13'd1;
                            state     <= S_RX_R;
                        end
                    end
                end

                default: state <= S_SYNC1;
            endcase
        end
    end

endmodule
