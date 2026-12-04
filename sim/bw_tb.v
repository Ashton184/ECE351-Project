// bw_tb.v - bw.v boundary cases (below/equal/above) + all 65,536 input pairs.
// Expected: ALL TESTS PASSED

`timescale 1ns / 1ps

module bw_tb;

    reg  [7:0] gray;
    reg  [7:0] threshold;
    wire [7:0] bw_out;

    integer pass_count = 0;
    integer fail_count = 0;
    integer exh_fail   = 0;
    integer g, t, k;

    bw dut (
        .gray      (gray),
        .threshold (threshold),
        .bw        (bw_out)
    );

    task check;
        input [7:0] g_in;
        input [7:0] t_in;
        input [7:0] expected;
        input [8*6-1:0] label;
        begin
            gray      = g_in;
            threshold = t_in;
            #1;
            if (bw_out === expected) begin
                pass_count = pass_count + 1;
                $display("PASS: %0s  gray=%3d thr=%3d -> %3d", label, g_in, t_in, bw_out);
            end else begin
                fail_count = fail_count + 1;
                $display("FAIL: %0s  gray=%3d thr=%3d -> %3d (expected %3d)",
                         label, g_in, t_in, bw_out, expected);
            end
        end
    endtask

    reg [7:0] thr_list [0:6];

    initial begin
        thr_list[0] = 8'd1;
        thr_list[1] = 8'd64;
        thr_list[2] = 8'd100;
        thr_list[3] = 8'd128;
        thr_list[4] = 8'd192;
        thr_list[5] = 8'd254;
        thr_list[6] = 8'd255;

        $display("=== Directed boundary cases ===");
        for (k = 0; k < 7; k = k + 1) begin
            check(thr_list[k] - 8'd1, thr_list[k], 8'd0,   "below");
            check(thr_list[k],        thr_list[k], 8'd255, "equal");
            if (thr_list[k] != 8'd255)
                check(thr_list[k] + 8'd1, thr_list[k], 8'd255, "above");
        end

        check(8'd0,   8'd0,   8'd255, "equal");
        check(8'd255, 8'd0,   8'd255, "above");
        check(8'd0,   8'd255, 8'd0,   "below");

        $display("=== Exhaustive 65,536-pair check ===");
        for (t = 0; t < 256; t = t + 1) begin
            for (g = 0; g < 256; g = g + 1) begin
                gray      = g;
                threshold = t;
                #1;
                if (bw_out !== ((g >= t) ? 8'd255 : 8'd0) ||
                    (bw_out !== 8'd0 && bw_out !== 8'd255))
                    exh_fail = exh_fail + 1;
            end
        end
        if (exh_fail == 0) begin
            pass_count = pass_count + 1;
            $display("PASS: all 65,536 (gray, threshold) pairs correct and binary");
        end else begin
            fail_count = fail_count + 1;
            $display("FAIL: %0d of 65,536 pairs wrong", exh_fail);
        end

        $display("----------------------------------------");
        $display("Passed: %0d   Failed: %0d", pass_count, fail_count);
        if (fail_count == 0)
            $display("ALL TESTS PASSED");
        else
            $display("SOME TESTS FAILED");
        $finish;
    end

endmodule
