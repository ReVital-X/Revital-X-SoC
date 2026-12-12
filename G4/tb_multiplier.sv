`timescale 1ns/1ps

// ============================================================================
// TESTBENCH : PIPELINED RADIX-4 WALLACE MULTIPLIER
// ============================================================================
// Features:
// 1. Directed Testing
// 2. Corner Case Testing
// 3. Random Testing
// 4. Automatic Scoreboard Checking
// 5. 3-Cycle Pipeline Verification
// 6. Signed Multiplication Verification
// 7. Pass/Fail Statistics
// ============================================================================

module tb_multiplier;

    // =========================================================================
    // DUT SIGNALS
    // =========================================================================

    logic clk;
    logic rst;

    logic signed [31:0] A;
    logic signed [31:0] B;

    logic signed [31:0] P_32;

    logic M_ctrl;

    // =========================================================================
    // DUT
    // =========================================================================

    Pipelined_M dut (
        .clk(clk),
        .rst(rst),
        .A(A),
        .B(B),
        .P_32(P_32),
        .M_ctrl(M_ctrl)
    );

    // =========================================================================
    // CLOCK GENERATION
    // =========================================================================

    always #5 clk = ~clk;

    // =========================================================================
    // SCOREBOARD VARIABLES
    // =========================================================================

    localparam int PIPELINE_LATENCY = 2;

    logic signed [31:0] expected_pipe [0:PIPELINE_LATENCY-1];
    logic               valid_pipe    [0:PIPELINE_LATENCY-1];

    logic signed [31:0] pending_expected;
    logic               pending_valid;

    integer total_tests;
    integer pass_count;
    integer fail_count;

    // =========================================================================
    // TASK : APPLY INPUTS
    // =========================================================================

    task apply_inputs(
        input logic signed [31:0] a_in,
        input logic signed [31:0] b_in
    );

        logic signed [63:0] full_product;

        begin

            @(negedge clk);

            A = a_in;
            B = b_in;

            // Golden Reference Model
            full_product = a_in * b_in;

            // Since M_ctrl = 0 -> lower 32 bits
            pending_expected = full_product[31:0];
            pending_valid    = 1'b1;

            $display("INPUT APPLIED @ %0t", $time);
            $display("A = %0d", a_in);
            $display("B = %0d", b_in);
            $display("Expected = %0d", full_product[31:0]);
            $display("--------------------------------------------");

        end

    endtask

    // =========================================================================
    // SCOREBOARD
    // =========================================================================

    always @(posedge clk) begin

        if (rst) begin

            for (int j = 0; j < PIPELINE_LATENCY; j++) begin

                expected_pipe[j] <= '0;
                valid_pipe[j]    <= 1'b0;

            end

            pending_valid <= 1'b0;

        end

        else begin

            expected_pipe[0] <= pending_expected;
            valid_pipe[0]    <= pending_valid;
            pending_valid    <= 1'b0;

            for (int j = 1; j < PIPELINE_LATENCY; j++) begin

                expected_pipe[j] <= expected_pipe[j-1];
                valid_pipe[j]    <= valid_pipe[j-1];

            end

        end

    end

    always @(negedge clk) begin

        if (!rst && valid_pipe[PIPELINE_LATENCY-1]) begin

            total_tests = total_tests + 1;

            if(P_32 === expected_pipe[PIPELINE_LATENCY-1]) begin

                pass_count = pass_count + 1;

                $display("PASS @ %0t", $time);
                $display("Expected = %0d", expected_pipe[PIPELINE_LATENCY-1]);
                $display("DUT      = %0d", P_32);
                $display("============================================");

            end

            else begin

                fail_count = fail_count + 1;

                $display("FAIL @ %0t", $time);
                $display("Expected = %0d", expected_pipe[PIPELINE_LATENCY-1]);
                $display("DUT      = %0d", P_32);
                $display("============================================");

            end

        end

    end

    // =========================================================================
    // MAIN TEST SEQUENCE
    // =========================================================================

    integer i;

    initial begin

        // ---------------------------------------------------------------------
        // INITIALIZATION
        // ---------------------------------------------------------------------

        clk = 0;
        rst = 1;

        A = 0;
        B = 0;

        M_ctrl = 0;

        total_tests = 0;
        pass_count  = 0;
        fail_count  = 0;

        pending_expected = 0;
        pending_valid    = 0;

        for (int j = 0; j < PIPELINE_LATENCY; j++) begin

            expected_pipe[j] = 0;
            valid_pipe[j]    = 0;

        end

        // ---------------------------------------------------------------------
        // WAVEFORM DUMP
        // ---------------------------------------------------------------------

        $dumpfile("multiplier_wave.vcd");
        $dumpvars(0, tb_multiplier);

        // ---------------------------------------------------------------------
        // RESET
        // ---------------------------------------------------------------------

        #20;
        rst = 0;

        $display("\n============================================");
        $display("STARTING MULTIPLIER VERIFICATION");
        $display("============================================");

        // =====================================================================
        // 1. DIRECTED TESTS
        // =====================================================================

        $display("\nDIRECTED TESTS");

        apply_inputs(12, 13);

        apply_inputs(5, 6);

        apply_inputs(20, 30);

        apply_inputs(100, 200);

        // =====================================================================
        // 2. ZERO TESTS
        // =====================================================================

        $display("\nZERO TESTS");

        apply_inputs(0, 999);

        apply_inputs(999, 0);

        apply_inputs(0, 0);

        // =====================================================================
        // 3. ONE TESTS
        // =====================================================================

        $display("\nONE TESTS");

        apply_inputs(1, 12345);

        apply_inputs(12345, 1);

        // =====================================================================
        // 4. NEGATIVE NUMBER TESTS
        // =====================================================================

        $display("\nSIGNED TESTS");

        apply_inputs(-5, 6);

        apply_inputs(5, -6);

        apply_inputs(-5, -6);

        apply_inputs(-100, 20);

        apply_inputs(-100, -20);

        // =====================================================================
        // 5. MAX/MIN VALUE TESTS
        // =====================================================================

        $display("\nBOUNDARY TESTS");

        apply_inputs(32'h7FFFFFFF, 1);

        apply_inputs(32'h7FFFFFFF, 2);

        apply_inputs(32'h80000000, 1);

        apply_inputs(32'hFFFFFFFF, 1);

        apply_inputs(32'hFFFFFFFF, 32'hFFFFFFFF);

        // =====================================================================
        // 6. BIT PATTERN TESTS
        // =====================================================================

        $display("\nPATTERN TESTS");

        apply_inputs(32'hAAAAAAAA, 32'h55555555);

        apply_inputs(32'h55555555, 32'hAAAAAAAA);

        apply_inputs(32'hFFFFFFFF, 32'hAAAAAAAA);

        apply_inputs(32'h0000FFFF, 32'hFFFF0000);

        // =====================================================================
        // 7. POWER OF TWO TESTS
        // =====================================================================

        $display("\nPOWER OF TWO TESTS");

        apply_inputs(2, 1024);

        apply_inputs(4, 2048);

        apply_inputs(8, 4096);

        apply_inputs(16, 8192);

        // =====================================================================
        // 8. RANDOM TESTING
        // =====================================================================

        $display("\nRANDOM TESTING");

        for(i = 0; i < 10; i++) begin

            apply_inputs($random, $random);

        end

        // =====================================================================
        // WAIT FOR PIPELINE TO FLUSH
        // =====================================================================

        repeat(5) @(posedge clk);

        // =====================================================================
        // FINAL REPORT
        // =====================================================================

        $display("\n============================================");
        $display("FINAL VERIFICATION REPORT");
        $display("============================================");

        $display("TOTAL TESTS = %0d", total_tests);
        $display("PASSED      = %0d", pass_count);
        $display("FAILED      = %0d", fail_count);

        if(fail_count == 0)
            $display("MULTIPLIER VERIFICATION PASSED");

        else
            $display("MULTIPLIER VERIFICATION FAILED");

        $display("============================================");

        $finish;

    end

endmodule
