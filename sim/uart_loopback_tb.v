// ============================================================================
// uart_loopback_tb.v - simulation test for the UART loopback
//
// What it does:
//   For each byte value in a list, the testbench acts like the PC:
//     1. It sends one 8N1 frame on 'rx' (start, 8 data bits LSB first, stop).
//     2. At the same time, it watches 'tx' and decodes the echoed frame by
//        sampling each bit in its middle.
//     3. It compares the echoed byte with the sent byte.
//   It prints PASS/FAIL for each byte and a final summary.
//
// Run with Icarus Verilog (example):
//   iverilog -g2005 -o sim_uart rtl/uart_rx.v rtl/uart_tx.v rtl/uart_loopback.v sim/uart_loopback_tb.v
//   vvp sim_uart
//
// The clock is 100 MHz (10 ns period), the same as the Basys 3.
// ============================================================================

`timescale 1ns / 1ps

module uart_loopback_tb;

    localparam CLKS_PER_BIT = 868;     // same value as the design
    localparam CLK_PERIOD   = 10;      // 10 ns = 100 MHz

    reg  clk = 1'b0;
    reg  rst = 1'b1;
    reg  rx  = 1'b1;                   // idle line is high
    wire tx;

    integer pass_count = 0;
    integer fail_count = 0;

    // Clock generator: toggles every 5 ns, giving a 10 ns period
    always #(CLK_PERIOD / 2) clk = ~clk;

    // Device under test
    uart_loopback #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) dut (
        .clk (clk),
        .rst (rst),
        .rx  (rx),
        .tx  (tx)
    );

    // -------------------------------------------------------------------------
    // Task: send one byte into rx as an 8N1 frame.
    // Each bit is held for exactly CLKS_PER_BIT clock cycles.
    // -------------------------------------------------------------------------
    task send_byte;
        input [7:0] value;
        integer i;
        begin
            // Start bit: pull the line low for one bit period
            rx = 1'b0;
            repeat (CLKS_PER_BIT) @(posedge clk);

            // Data bits, LSB first
            for (i = 0; i < 8; i = i + 1) begin
                rx = value[i];
                repeat (CLKS_PER_BIT) @(posedge clk);
            end

            // Stop bit: return the line high for one bit period
            rx = 1'b1;
            repeat (CLKS_PER_BIT) @(posedge clk);
        end
    endtask

    // -------------------------------------------------------------------------
    // Task: decode one byte from tx, the way a receiver would.
    // It waits for the falling edge of the start bit, moves to the middle of
    // the start bit (434 cycles), then samples each following bit 868 cycles later.
    // -------------------------------------------------------------------------
    task recv_byte;
        output [7:0] value;
        integer i;
        begin
            value = 8'd0;

            // Wait for the start bit (line goes low)
            @(negedge tx);

            // Move to the middle of the start bit
            repeat (CLKS_PER_BIT / 2) @(posedge clk);

            // Check the start bit is still low
            if (tx !== 1'b0)
                $display("  WARNING: start bit not low at its midpoint");

            // Sample the 8 data bits, each in its middle
            for (i = 0; i < 8; i = i + 1) begin
                repeat (CLKS_PER_BIT) @(posedge clk);
                value[i] = tx;
            end

            // Wait through the stop bit so the next frame starts clean
            repeat (CLKS_PER_BIT) @(posedge clk);
        end
    endtask

    // -------------------------------------------------------------------------
    // Test one byte: send it on rx and check the echo on tx.
    // send_byte and recv_byte run in parallel (fork/join), because the echo
    // starts before the sent frame finishes.
    // -------------------------------------------------------------------------
    task test_byte;
        input [7:0] value;
        reg [7:0] echoed;
        begin
            fork
                send_byte(value);
                recv_byte(echoed);
            join

            if (echoed === value) begin
                pass_count = pass_count + 1;
                $display("PASS: sent 0x%02h, echoed 0x%02h", value, echoed);
            end else begin
                fail_count = fail_count + 1;
                $display("FAIL: sent 0x%02h, echoed 0x%02h", value, echoed);
            end

            // Short gap before the next frame
            repeat (CLKS_PER_BIT) @(posedge clk);
        end
    endtask

    // -------------------------------------------------------------------------
    // Main test sequence
    // -------------------------------------------------------------------------
    integer v;

    initial begin
        // Reset for a few clock cycles
        rst = 1'b1;
        repeat (5) @(posedge clk);
        rst = 1'b0;
        repeat (10) @(posedge clk);

        // A few hand-picked values first
        test_byte(8'h00);
        test_byte(8'hFF);
        test_byte(8'hA5);
        test_byte(8'h3C);

        // Then all 256 values, like the hardware test
        for (v = 0; v < 256; v = v + 1)
            test_byte(v[7:0]);

        $display("----------------------------------------");
        $display("Passed: %0d   Failed: %0d", pass_count, fail_count);
        if (fail_count == 0)
            $display("ALL TESTS PASSED");
        else
            $display("SOME TESTS FAILED");

        $finish;
    end

endmodule
