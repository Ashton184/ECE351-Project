// top_bw_tb.v - integrated test of top.v: gray mode, B/W at several thresholds,
// switch change mid-frame, timeout recovery. 16-pixel frames, real UART timing.
// Expected: ALL TESTS PASSED

`timescale 1ns / 1ps

module top_bw_tb;

    localparam CLKS_PER_BIT = 868;
    localparam CLK_PERIOD   = 10;
    localparam NUM_PIXELS   = 16;
    localparam TIMEOUT_CLKS = 50_000;     // shortened for simulation

    reg        clk = 1'b0;
    reg        rst = 1'b1;
    reg        rx  = 1'b1;
    wire       tx;
    reg        sw_mode = 1'b0;
    reg  [7:0] sw_thr  = 8'd0;
    wire       led_mode;
    wire [7:0] led_thr;

    integer pass_count = 0;
    integer fail_count = 0;
    integer frame_fail = 0;

    always #(CLK_PERIOD / 2) clk = ~clk;

    top #(
        .CLKS_PER_BIT (CLKS_PER_BIT),
        .NUM_PIXELS   (NUM_PIXELS),
        .TIMEOUT_CLKS (TIMEOUT_CLKS)
    ) dut (
        .clk      (clk),
        .rst      (rst),
        .rx       (rx),
        .tx       (tx),
        .sw_mode  (sw_mode),
        .sw_thr   (sw_thr),
        .led_mode (led_mode),
        .led_thr  (led_thr)
    );

    // Test image (R=G=B gives gray = that value, for boundary pixels)
    reg [7:0] pr [0:NUM_PIXELS-1];
    reg [7:0] pg [0:NUM_PIXELS-1];
    reg [7:0] pb [0:NUM_PIXELS-1];

    task set_px;
        input integer i;
        input [7:0] r, g, b;
        begin pr[i] = r; pg[i] = g; pb[i] = b; end
    endtask

    initial begin
        set_px( 0,   0,   0,   0);   // black
        set_px( 1, 255, 255, 255);   // white
        set_px( 2,  63,  63,  63);   // gray 63  (below 64)
        set_px( 3,  64,  64,  64);   // gray 64  (equal 64)
        set_px( 4,  65,  65,  65);   // gray 65  (above 64)
        set_px( 5, 191, 191, 191);   // gray 191 (below 192)
        set_px( 6, 192, 192, 192);   // gray 192 (equal 192)
        set_px( 7, 193, 193, 193);   // gray 193 (above 192)
        set_px( 8, 255,   0,   0);   // red   -> 76
        set_px( 9,   0, 255,   0);   // green -> 149
        set_px(10,   0,   0, 255);   // blue  -> 28
        set_px(11, 100, 150, 200);   // mixed -> 140
        set_px(12, 8'hAA, 8'h55, 8'hAA); // header bytes inside pixel data
        set_px(13, 128, 128, 128);   // 128
        set_px(14,  10, 200,  30);
        set_px(15, 250,  20, 180);
    end

    // Reference model
    function [7:0] gray_ref;
        input [7:0] r, g, b;
        reg [15:0] s;
        begin
            s = 16'd77 * r + 16'd150 * g + 16'd29 * b;
            gray_ref = s[15:8];
        end
    endfunction

    function [7:0] expected;
        input integer i;
        input mode;
        input [7:0] thr;
        reg [7:0] gv;
        begin
            gv = gray_ref(pr[i], pg[i], pb[i]);
            if (mode)
                expected = (gv >= thr) ? 8'd255 : 8'd0;
            else
                expected = gv;
        end
    endfunction

    // UART helpers
    task send_byte;
        input [7:0] value;
        integer i;
        begin
            rx = 1'b0;
            repeat (CLKS_PER_BIT) @(posedge clk);
            for (i = 0; i < 8; i = i + 1) begin
                rx = value[i];
                repeat (CLKS_PER_BIT) @(posedge clk);
            end
            rx = 1'b1;
            repeat (CLKS_PER_BIT) @(posedge clk);
        end
    endtask

    task recv_byte;
        output [7:0] value;
        integer i;
        begin
            value = 8'd0;
            @(negedge tx);
            repeat (CLKS_PER_BIT / 2) @(posedge clk);
            for (i = 0; i < 8; i = i + 1) begin
                repeat (CLKS_PER_BIT) @(posedge clk);
                value[i] = tx;
            end
            repeat (CLKS_PER_BIT) @(posedge clk);
        end
    endtask

    // Send a frame and check replies. change_at >= 0 moves the switches after that pixel.
    task run_frame;
        input [8*40-1:0] name;
        input            exp_mode;
        input [7:0]      exp_thr;
        input integer    change_at;
        input            new_mode;
        input [7:0]      new_thr;
        integer i;
        reg [7:0] reply, exp;
        begin
            frame_fail = 0;
            $display("=== %0s (mode=%0d thr=%0d) ===", name, exp_mode, exp_thr);
            send_byte(8'hAA);
            send_byte(8'h55);
            for (i = 0; i < NUM_PIXELS; i = i + 1) begin
                send_byte(pr[i]);
                send_byte(pg[i]);
                fork
                    send_byte(pb[i]);
                    recv_byte(reply);
                join
                exp = expected(i, exp_mode, exp_thr);
                if (reply === exp) begin
                    pass_count = pass_count + 1;
                end else begin
                    fail_count = fail_count + 1;
                    frame_fail = frame_fail + 1;
                    $display("FAIL: pixel %0d RGB=(%0d,%0d,%0d) got %0d expected %0d",
                             i, pr[i], pg[i], pb[i], reply, exp);
                end
                if (exp_mode && reply !== 8'd0 && reply !== 8'd255) begin
                    fail_count = fail_count + 1;
                    frame_fail = frame_fail + 1;
                    $display("FAIL: pixel %0d B/W output %0d is not 0 or 255", i, reply);
                end
                if (i == change_at) begin
                    sw_mode = new_mode;
                    sw_thr  = new_thr;
                end
            end
            if (led_mode !== exp_mode || led_thr !== exp_thr) begin
                fail_count = fail_count + 1;
                frame_fail = frame_fail + 1;
                $display("FAIL: LEDs show mode=%0d thr=%0d", led_mode, led_thr);
            end
            if (frame_fail == 0)
                $display("PASS: all %0d pixels correct", NUM_PIXELS);
            repeat (CLKS_PER_BIT) @(posedge clk);
        end
    endtask

    task set_switches;
        input mode;
        input [7:0] thr;
        begin
            sw_mode = mode;
            sw_thr  = thr;
            repeat (10) @(posedge clk);
        end
    endtask

    initial begin
        rst = 1'b1;
        repeat (5) @(posedge clk);
        rst = 1'b0;
        repeat (10) @(posedge clk);

        set_switches(1'b0, 8'd0);
        run_frame("1. Grayscale mode", 1'b0, 8'd0, -1, 1'b0, 8'd0);

        set_switches(1'b1, 8'd64);
        run_frame("2. B/W threshold 64", 1'b1, 8'd64, -1, 1'b0, 8'd0);

        set_switches(1'b1, 8'd192);
        run_frame("3. B/W threshold 192", 1'b1, 8'd192, -1, 1'b0, 8'd0);

        set_switches(1'b1, 8'd0);
        run_frame("4a. B/W threshold 0", 1'b1, 8'd0, -1, 1'b0, 8'd0);

        set_switches(1'b1, 8'd255);
        run_frame("4b. B/W threshold 255", 1'b1, 8'd255, -1, 1'b0, 8'd0);

        // Switches moved mid-frame: this frame keeps B/W 64, next uses gray
        set_switches(1'b1, 8'd64);
        run_frame("5a. Switch moved mid-frame", 1'b1, 8'd64, 5, 1'b0, 8'd200);
        run_frame("5b. Next frame uses new switches", 1'b0, 8'd200, -1, 1'b0, 8'd0);

        // Partial frame, then silence until timeout
        $display("=== 6. Interrupted frame + timeout recovery ===");
        set_switches(1'b1, 8'd128);
        send_byte(8'hAA);
        send_byte(8'h55);
        send_byte(8'd12);
        send_byte(8'd34);
        repeat (TIMEOUT_CLKS + 1000) @(posedge clk);
        run_frame("6. Frame after timeout", 1'b1, 8'd128, -1, 1'b0, 8'd0);

        set_switches(1'b0, 8'd0);
        run_frame("7. Grayscale baseline again", 1'b0, 8'd0, -1, 1'b0, 8'd0);

        $display("----------------------------------------");
        $display("Pixels passed: %0d   Failed: %0d", pass_count, fail_count);
        if (fail_count == 0)
            $display("ALL TESTS PASSED");
        else
            $display("SOME TESTS FAILED");
        $finish;
    end

endmodule
