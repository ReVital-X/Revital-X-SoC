`timescale 1ns/1ps

// ============================================================================
// TESTBENCH : PIPELINED RADIX-4 WALLACE MULTIPLIER (Pipelined_M)
// ============================================================================
// Features:
// 1. Directed Testing (MUL & MULH)
// 2. Corner Case & Boundary Testing
// 3. Random Testing (M_ctrl = 0 and M_ctrl = 1)
// 4. Handshake Verification (start -> 2-cycle latency -> 1-cycle M_over pulse)
// 5. Signed 32x32 -> 64-bit Golden Reference Checking
// 6. Pass/Fail Statistics
// ============================================================================

module tb_multiplier;

    // =========================================================================
    // DUT SIGNALS
    // =========================================================================
    logic               clk;
    logic               rst;
    logic               start;
    logic               M_over;
    logic signed [31:0] A;
    logic signed [31:0] B;
    logic signed [31:0] P_32;
    logic               M_ctrl;

    // =========================================================================
    // DUT INSTANTIATION
    // =========================================================================
    Pipelined_M dut (
        .clk    (clk),
        .rst    (rst),
        .start  (start),
        .M_over (M_over),
        .A      (A),
        .B      (B),
        .P_32   (P_32),
        .M_ctrl (M_ctrl)
    );

    // =========================================================================
    // CLOCK GENERATION (100 MHz)
    // =========================================================================
    always #5 clk = ~clk;

    // =========================================================================
    // SCOREBOARD COUNTERS
    // =========================================================================
    integer total_tests;
    integer pass_count;
    integer fail_count;

    // =========================================================================
    // TASK : APPLY INPUTS, PULSE START, AND VERIFY M_over + P_32
    // =========================================================================
    task automatic apply_inputs(
        input logic signed [31:0] a_in,
        input logic signed [31:0] b_in,
        input logic               m_ctrl_in = 1'b0
    );
        logic signed [63:0] full_product;
        logic signed [31:0] expected_p32;

        begin
            // Golden 64-bit signed reference model
            full_product = 64'($signed(a_in)) * 64'($signed(b_in));
            expected_p32 = m_ctrl_in ? full_product[63:32] : full_product[31:0];

            // Cycle 0: Drive operands and assert start for 1 cycle
            @(negedge clk);
            A      = a_in;
            B      = b_in;
            M_ctrl = m_ctrl_in;
            start  = 1'b1;

            // posedge 1: DUT latches Stage 1 (pp_next <= pp, v1 <= 1)
            @(posedge clk);

            // Cycle 1: Deassert start so M_over pulses cleanly for 1 cycle
            @(negedge clk);
            start = 1'b0;

            // posedge 2: DUT latches Stage 2 (s6_next/c6_next, v2 <= 1, M_over = 1)
            @(posedge clk);
            #1; // Allow combinational CLA + P_32 + M_over to settle

            total_tests = total_tests + 1;

            if ((M_over === 1'b1) && (P_32 === expected_p32)) begin
                pass_count = pass_count + 1;
                $display("PASS @ %0t | %s | A=%0d (0x%08h) B=%0d (0x%08h) | Exp=0x%08h DUT=0x%08h | M_over=%0b",
                         $time, (m_ctrl_in ? "MULH" : "MUL "), a_in, a_in, b_in, b_in, expected_p32, P_32, M_over);
            end else begin
                fail_count = fail_count + 1;
                $error("FAIL @ %0t | %s | A=%0d (0x%08h) B=%0d (0x%08h) | Exp=0x%08h DUT=0x%08h | M_over=%0b (exp 1)",
                       $time, (m_ctrl_in ? "MULH" : "MUL "), a_in, a_in, b_in, b_in, expected_p32, P_32, M_over);
            end

            // Verify M_over deasserts on the next cycle and P_32 holds its value
            @(posedge clk);
            #1;
            if ((M_over !== 1'b0) || (P_32 !== expected_p32)) begin
                fail_count = fail_count + 1;
                $error("FAIL (HOLD/M_over) @ %0t | Expected M_over=0 & P_32=0x%08h | Got M_over=%0b P_32=0x%08h",
                       $time, expected_p32, M_over, P_32);
            end
        end
    endtask

    // =========================================================================
    // MAIN TEST SEQUENCE
    // =========================================================================
    integer i;

    initial begin
        // ---------------------------------------------------------------------
        // INITIALIZATION
        // ---------------------------------------------------------------------
        clk    = 1'b0;
        rst    = 1'b1;
        start  = 1'b0;
        A      = 32'sd0;
        B      = 32'sd0;
        M_ctrl = 1'b0;

        total_tests = 0;
        pass_count  = 0;
        fail_count  = 0;

        $dumpfile("multiplier_wave.vcd");
        $dumpvars(0, tb_multiplier);

        // ---------------------------------------------------------------------
        // RESET CHECK
        // ---------------------------------------------------------------------
        repeat (2) @(posedge clk);
        #1;
        if (M_over !== 1'b0 || P_32 !== 32'd0) begin
            fail_count = fail_count + 1;
            $error("FAIL (RESET) @ %0t | Expected M_over=0, P_32=0 | Got M_over=%0b, P_32=0x%08h",
                   $time, M_over, P_32);
        end
        @(negedge clk);
        rst = 1'b0;

        $display("\n============================================");
        $display("STARTING Pipelined_M VERIFICATION");
        $display("============================================");

        // 1. DIRECTED TESTS (MUL, M_ctrl = 0)
        $display("\n--- 1. DIRECTED TESTS (MUL) ---");
        apply_inputs(12, 13, 1'b0);
        apply_inputs(5, 6, 1'b0);
        apply_inputs(20, 30, 1'b0);
        apply_inputs(100, 200, 1'b0);

        // 2. ZERO TESTS
        $display("\n--- 2. ZERO TESTS ---");
        apply_inputs(0, 999, 1'b0);
        apply_inputs(999, 0, 1'b0);
        apply_inputs(0, 0, 1'b0);

        // 3. ONE TESTS
        $display("\n--- 3. ONE TESTS ---");
        apply_inputs(1, 12345, 1'b0);
        apply_inputs(12345, 1, 1'b0);

        // 4. NEGATIVE NUMBER TESTS
        $display("\n--- 4. SIGNED TESTS ---");
        apply_inputs(-5, 6, 1'b0);
        apply_inputs(5, -6, 1'b0);
        apply_inputs(-5, -6, 1'b0);
        apply_inputs(-100, 20, 1'b0);
        apply_inputs(-100, -20, 1'b0);

        // 5. MAX/MIN BOUNDARY TESTS (MUL & MULH)
        $display("\n--- 5. BOUNDARY TESTS (MUL & MULH) ---");
        apply_inputs(32'sh7FFFFFFF, 32'sd1,          1'b0);
        apply_inputs(32'sh7FFFFFFF, 32'sd2,          1'b0);
        apply_inputs(32'sh7FFFFFFF, 32'sd2,          1'b1); // MULH check
        apply_inputs(32'sh80000000, 32'sd1,          1'b0);
        apply_inputs(32'sh80000000, 32'sh80000000,   1'b0); // MIN_INT * MIN_INT low
        apply_inputs(32'sh80000000, 32'sh80000000,   1'b1); // MIN_INT * MIN_INT high
        apply_inputs(32'shFFFFFFFF, 32'sd1,          1'b0);
        apply_inputs(32'shFFFFFFFF, 32'sd1,          1'b1); // -1 * 1 high = -1
        apply_inputs(32'shFFFFFFFF, 32'shFFFFFFFF,   1'b0);
        apply_inputs(32'shFFFFFFFF, 32'shFFFFFFFF,   1'b1); // -1 * -1 high = 0

        // 6. BIT PATTERN TESTS (MUL & MULH)
        $display("\n--- 6. PATTERN TESTS ---");
        apply_inputs(32'shAAAAAAAA, 32'sh55555555, 1'b0);
        apply_inputs(32'shAAAAAAAA, 32'sh55555555, 1'b1);
        apply_inputs(32'sh55555555, 32'shAAAAAAAA, 1'b0);
        apply_inputs(32'shFFFFFFFF, 32'shAAAAAAAA, 1'b0);
        apply_inputs(32'sh0000FFFF, 32'shFFFF0000, 1'b0);
        apply_inputs(32'sh0000FFFF, 32'shFFFF0000, 1'b1);

        // 7. POWER OF TWO TESTS
        $display("\n--- 7. POWER OF TWO TESTS ---");
        apply_inputs(2, 1024, 1'b0);
        apply_inputs(4, 2048, 1'b0);
        apply_inputs(8, 4096, 1'b0);
        apply_inputs(16, 8192, 1'b0);

        // 8. RANDOM TESTING (MUL & MULH)
        $display("\n--- 8. RANDOM TESTING (50 MUL + 50 MULH) ---");
        for (i = 0; i < 50; i = i + 1) begin
            apply_inputs($urandom(), $urandom(), 1'b0);
            apply_inputs($urandom(), $urandom(), 1'b1);
        end

        // ---------------------------------------------------------------------
        // FINAL REPORT
        // ---------------------------------------------------------------------
        $display("\n============================================");
        $display("FINAL VERIFICATION REPORT");
        $display("============================================");
        $display("TOTAL TESTS = %0d", total_tests);
        $display("PASSED      = %0d", pass_count);
        $display("FAILED      = %0d", fail_count);

        if (fail_count == 0)
            $display("MULTIPLIER VERIFICATION PASSED");
        else
            $display("MULTIPLIER VERIFICATION FAILED");

        $display("============================================");
        $finish;
    end

endmodule
