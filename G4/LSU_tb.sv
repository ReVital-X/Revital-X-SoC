`timescale 1ns/1ps

module tb_lsu;

  // --------------------------------------------------
  // Clock / Reset
  // --------------------------------------------------
  logic clk;
  logic rst;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  // --------------------------------------------------
  // DUT Signals
  // --------------------------------------------------
  logic        data_req_o;
  logic        data_gnt_i;
  logic        data_rvalid_i;

  logic [31:0] data_addr_o;
  logic        data_we_o;
  logic [3:0]  data_be_o;
  logic [31:0] data_wdata_o;
  logic [31:0] data_rdata_i;

  logic        req_i;
  logic        we_i;
  logic [1:0]  type_i;      // 00=word, 01=half, 10=byte
  logic        sign_ext_i;
  logic [31:0] addr_i;
  logic [31:0] wdata_i;

  logic [31:0] rdata_o;
  logic        rvalid_o;
  logic        busy_o;

  // --------------------------------------------------
  // DUT Instantiation
  // --------------------------------------------------
  LSU_RVX dut (
    .clk           (clk),
    .rst           (rst),

    .data_req_o    (data_req_o),
    .data_gnt_i    (data_gnt_i),
    .data_rvalid_i (data_rvalid_i),

    .data_addr_o   (data_addr_o),
    .data_we_o     (data_we_o),
    .data_be_o     (data_be_o),
    .data_wdata_o  (data_wdata_o),
    .data_rdata_i  (data_rdata_i),

    .req_i         (req_i),
    .we_i          (we_i),
    .type_i        (type_i),
    .sign_ext_i    (sign_ext_i),
    .addr_i        (addr_i),
    .wdata_i       (wdata_i),

    .rdata_o       (rdata_o),
    .rvalid_o      (rvalid_o),
    .busy_o        (busy_o)
  );

  int pass_count = 0;
  int fail_count = 0;

  // --------------------------------------------------
  // Functional Coverage (Checklist 4.7)
  // --------------------------------------------------
  covergroup lsu_cg with function sample(
    logic       we,
    logic [1:0] typ,
    logic [1:0] off,
    logic       sext
  );
    option.per_instance = 1;

    cp_we: coverpoint we {
      bins load  = {1'b0};
      bins store = {1'b1};
    }

    cp_type: coverpoint typ {
      bins word = {2'b00};
      bins half = {2'b01};
      bins byt  = {2'b10};
    }

    cp_offset: coverpoint off {
      bins off0 = {2'b00};
      bins off1 = {2'b01};
      bins off2 = {2'b10};
      bins off3 = {2'b11};
    }

    cp_sign: coverpoint sext iff (!we && (typ != 2'b00)) {
      bins unsigned_ld = {1'b0};
      bins signed_ld   = {1'b1};
    }

    cross_size_offset: cross cp_we, cp_type, cp_offset;
  endgroup

  lsu_cg cov = new();

  // --------------------------------------------------
  // Reset (Active-High Synchronous)
  // --------------------------------------------------
  task automatic reset_dut();
    rst           = 1'b1;
    data_gnt_i    = 1'b0;
    data_rvalid_i = 1'b0;
    data_rdata_i  = 32'd0;
    req_i         = 1'b0;
    we_i          = 1'b0;
    type_i        = 2'b00;
    sign_ext_i    = 1'b0;
    addr_i        = 32'd0;
    wdata_i       = 32'd0;

    repeat (4) @(posedge clk);
    @(negedge clk);
    rst = 1'b0;
    @(posedge clk);
  endtask

  // --------------------------------------------------
  // Issue 1-Cycle Request to LSU (IDLE -> REQ1)
  // --------------------------------------------------
  task automatic start_req(
    input logic        we,
    input logic [1:0]  typ,
    input logic        sext,
    input logic [31:0] addr,
    input logic [31:0] wdata
  );
    @(negedge clk);
    req_i      = 1'b1;
    we_i       = we;
    type_i     = typ;
    sign_ext_i = sext;
    addr_i     = addr;
    wdata_i    = wdata;

    @(posedge clk); // Latched on IDLE -> REQ1
    @(negedge clk);
    req_i      = 1'b0;
  endtask

  // --------------------------------------------------
  // Wait for REQ, Optionally Delay Grant, Check Bus
  // --------------------------------------------------
  task automatic handle_bus_req(
    input  int          gnt_delay,
    input  logic [31:0] exp_addr,
    input  logic        exp_we,
    input  logic [3:0]  exp_be,
    input  string       tag
  );
    int wd = 0;
    while (!data_req_o && wd < 20) begin
      @(posedge clk);
      #1;
      wd++;
    end
    if (!data_req_o) begin
      fail_count++;
      $error("[FAIL][%s] Timeout waiting for data_req_o", tag);
      return;
    end

    // Hold grant low for gnt_delay cycles to verify stall/backpressure
    repeat (gnt_delay) begin
      if (!data_req_o || !busy_o) begin
        fail_count++;
        $error("[FAIL][%s] data_req_o/busy_o dropped during grant delay!", tag);
      end
      @(posedge clk);
      #1;
    end

    // Check address, write-enable, and byte-enable while in REQ1/REQ2
    if ((data_addr_o === exp_addr) && (data_we_o === exp_we) && (data_be_o === exp_be)) begin
      pass_count++;
      $display("[PASS][%s] BUS REQ Addr=0x%08h WE=%0b BE=%04b WDATA=0x%08h",
               tag, data_addr_o, data_we_o, data_be_o, data_wdata_o);
    end else begin
      fail_count++;
      $error("[FAIL][%s] BUS REQ Mismatch | EXP(Addr=0x%08h WE=%0b BE=%04b) != DUT(Addr=0x%08h WE=%0b BE=%04b)",
             tag, exp_addr, exp_we, exp_be, data_addr_o, data_we_o, data_be_o);
    end

    // Pulse data_gnt_i for 1 cycle
    @(negedge clk);
    data_gnt_i = 1'b1;
    @(posedge clk);
    @(negedge clk);
    data_gnt_i = 1'b0;
  endtask

  // --------------------------------------------------
  // Return RVALID (with optional delay) and Check rdata_o
  // --------------------------------------------------
  task automatic handle_rvalid(
    input int          rvalid_delay,
    input logic [31:0] ret_data,
    input bit          expect_final_rvalid,
    input bit          check_load_data,
    input logic [31:0] exp_rdata,
    input string       tag
  );
    repeat (rvalid_delay) @(posedge clk);

    @(negedge clk);
    data_rdata_i  = ret_data;
    data_rvalid_i = 1'b1;
    #1; // rvalid_o and rdata_o are combinational during data_rvalid_i

    if (rvalid_o !== expect_final_rvalid) begin
      fail_count++;
      $error("[FAIL][%s] rvalid_o=%0b expected %0b", tag, rvalid_o, expect_final_rvalid);
    end else if (check_load_data) begin
      if (rdata_o === exp_rdata) begin
        pass_count++;
        $display("[PASS][%s] LOAD DATA Expected=0x%08h Actual=0x%08h", tag, exp_rdata, rdata_o);
      end else begin
        fail_count++;
        $error("[FAIL][%s] LOAD DATA Expected=0x%08h Actual=0x%08h", tag, exp_rdata, rdata_o);
      end
    end

    @(posedge clk);
    @(negedge clk);
    data_rvalid_i = 1'b0;
  endtask

  // --------------------------------------------------
  // High-Level Transaction Helpers
  // --------------------------------------------------
  task automatic test_aligned_store(
    input logic [1:0]  typ,
    input logic [31:0] addr,
    input logic [31:0] wdata,
    input logic [3:0]  exp_be,
    input string       tag
  );
    start_req(1'b1, typ, 1'b0, addr, wdata);
    handle_bus_req(0, {addr[31:2], 2'b00}, 1'b1, exp_be, tag);
    handle_rvalid(0, 32'd0, 1'b1, 1'b0, 32'd0, tag);
    cov.sample(1'b1, typ, addr[1:0], 1'b0);
    @(posedge clk);
  endtask

  task automatic test_misaligned_store(
    input logic [1:0]  typ,
    input logic [31:0] addr,
    input logic [31:0] wdata,
    input logic [3:0]  exp_be1,
    input logic [3:0]  exp_be2,
    input string       tag
  );
    logic [31:0] base = {addr[31:2], 2'b00};
    start_req(1'b1, typ, 1'b0, addr, wdata);
    // Transfer 1
    handle_bus_req(0, base, 1'b1, exp_be1, {tag, "_T1"});
    handle_rvalid(0, 32'd0, 1'b0, 1'b0, 32'd0, {tag, "_T1"});
    // Transfer 2
    handle_bus_req(0, base + 32'd4, 1'b1, exp_be2, {tag, "_T2"});
    handle_rvalid(0, 32'd0, 1'b1, 1'b0, 32'd0, {tag, "_T2"});
    cov.sample(1'b1, typ, addr[1:0], 1'b0);
    @(posedge clk);
  endtask

  task automatic test_aligned_load(
    input logic [1:0]  typ,
    input logic        sext,
    input logic [31:0] addr,
    input logic [3:0]  exp_be,
    input logic [31:0] mem_word,
    input logic [31:0] exp_rdata,
    input int          gnt_delay,
    input int          rvalid_delay,
    input string       tag
  );
    start_req(1'b0, typ, sext, addr, 32'd0);
    handle_bus_req(gnt_delay, {addr[31:2], 2'b00}, 1'b0, exp_be, tag);
    handle_rvalid(rvalid_delay, mem_word, 1'b1, 1'b1, exp_rdata, tag);
    cov.sample(1'b0, typ, addr[1:0], sext);
    @(posedge clk);
  endtask

  task automatic test_misaligned_load(
    input logic [1:0]  typ,
    input logic        sext,
    input logic [31:0] addr,
    input logic [3:0]  exp_be1,
    input logic [3:0]  exp_be2,
    input logic [31:0] word1,
    input logic [31:0] word2,
    input logic [31:0] exp_rdata,
    input string       tag
  );
    logic [31:0] base = {addr[31:2], 2'b00};
    start_req(1'b0, typ, sext, addr, 32'd0);
    // Transfer 1
    handle_bus_req(0, base, 1'b0, exp_be1, {tag, "_T1"});
    handle_rvalid(0, word1, 1'b0, 1'b0, 32'd0, {tag, "_T1"});
    // Transfer 2
    handle_bus_req(0, base + 32'd4, 1'b0, exp_be2, {tag, "_T2"});
    handle_rvalid(0, word2, 1'b1, 1'b1, exp_rdata, {tag, "_T2"});
    cov.sample(1'b0, typ, addr[1:0], sext);
    @(posedge clk);
  endtask

  // --------------------------------------------------
  // Main Test Sequence
  // --------------------------------------------------
  initial begin
    $dumpfile("lsu_wave.vcd");
    $dumpvars(0, tb_lsu);

    reset_dut();

    $display("==========================================");
    $display(" STARTING LSU_RVX UNIT VERIFICATION");
    $display("==========================================");

    // 1-3. Aligned Stores (SW, SH, SB) + All Byte/Half Offsets
    test_aligned_store(2'b00, 32'h100, 32'hDEADBEEF, 4'b1111, "SW_OFF0");
    test_aligned_store(2'b01, 32'h100, 32'h0000ABCD, 4'b0011, "SH_OFF0");
    test_aligned_store(2'b01, 32'h101, 32'h0000ABCD, 4'b0110, "SH_OFF1");
    test_aligned_store(2'b01, 32'h102, 32'h0000ABCD, 4'b1100, "SH_OFF2");
    test_aligned_store(2'b10, 32'h100, 32'h000000AA, 4'b0001, "SB_OFF0");
    test_aligned_store(2'b10, 32'h101, 32'h000000BB, 4'b0010, "SB_OFF1");
    test_aligned_store(2'b10, 32'h102, 32'h000000CC, 4'b0100, "SB_OFF2");
    test_aligned_store(2'b10, 32'h103, 32'h000000DD, 4'b1000, "SB_OFF3");

    // Misaligned Stores (SW off 1..3, SH off 3)
    test_misaligned_store(2'b00, 32'h101, 32'h11223344, 4'b1110, 4'b0001, "MIS_SW_OFF1");
    test_misaligned_store(2'b00, 32'h102, 32'h11223344, 4'b1100, 4'b0011, "MIS_SW_OFF2");
    test_misaligned_store(2'b00, 32'h103, 32'h11223344, 4'b1000, 4'b0111, "MIS_SW_OFF3");
    test_misaligned_store(2'b01, 32'h103, 32'h0000ABCD, 4'b1000, 4'b0001, "MIS_SH_OFF3");

    // 4-8. Aligned Loads (LW, LH, LB, LBU, LHU + Negative Sign Ext + All Offsets)
    test_aligned_load(2'b00, 1'b0, 32'h100, 4'b1111, 32'h11223344, 32'h11223344, 0, 0, "LW_OFF0");
    test_aligned_load(2'b01, 1'b1, 32'h100, 4'b0011, 32'h11223344, 32'h00003344, 0, 0, "LH_POS_OFF0");
    test_aligned_load(2'b01, 1'b1, 32'h101, 4'b0110, 32'h11802244, 32'hFFFF8022, 0, 0, "LH_NEG_OFF1");
    test_aligned_load(2'b01, 1'b1, 32'h102, 4'b1100, 32'h80003344, 32'hFFFF8000, 0, 0, "LH_NEG_OFF2");
    test_aligned_load(2'b01, 1'b0, 32'h100, 4'b0011, 32'h00008000, 32'h00008000, 0, 0, "LHU_OFF0");
    test_aligned_load(2'b10, 1'b1, 32'h100, 4'b0001, 32'h11223344, 32'h00000044, 0, 0, "LB_POS_OFF0");
    test_aligned_load(2'b10, 1'b1, 32'h101, 4'b0010, 32'h11228044, 32'hFFFFFF80, 0, 0, "LB_NEG_OFF1");
    test_aligned_load(2'b10, 1'b0, 32'h102, 4'b0100, 32'h11803344, 32'h00000080, 0, 0, "LBU_OFF2");
    test_aligned_load(2'b10, 1'b0, 32'h103, 4'b1000, 32'h80223344, 32'h00000080, 0, 0, "LBU_OFF3");

    // 9-12. Misaligned Loads (LW off 1..3, LH/LHU off 3)
    test_misaligned_load(2'b00, 1'b0, 32'h101, 4'b1110, 4'b0001, 32'h44332211, 32'h88776655, 32'h55443322, "MIS_LW_OFF1");
    test_misaligned_load(2'b00, 1'b0, 32'h102, 4'b1100, 4'b0011, 32'h44332211, 32'h88776655, 32'h66554433, "MIS_LW_OFF2");
    test_misaligned_load(2'b00, 1'b0, 32'h103, 4'b1000, 4'b0111, 32'h44332211, 32'h88776655, 32'h77665544, "MIS_LW_OFF3");
    test_misaligned_load(2'b01, 1'b0, 32'h103, 4'b1000, 4'b0001, 32'h44332211, 32'h88776655, 32'h00005544, "MIS_LHU_OFF3");
    test_misaligned_load(2'b01, 1'b1, 32'h103, 4'b1000, 4'b0001, 32'h44332211, 32'h88776680, 32'hFFFF8044, "MIS_LH_NEG_OFF3");

    // 13-14. Delayed Grant (5 cycles) & Delayed Rvalid (8 cycles)
    test_aligned_load(2'b00, 1'b0, 32'h100, 4'b1111, 32'hCAFEBABE, 32'hCAFEBABE, 5, 0, "DELAYED_GRANT");
    test_aligned_load(2'b00, 1'b0, 32'h100, 4'b1111, 32'h12345678, 32'h12345678, 0, 8, "DELAYED_RVALID");

    // --------------------------------------------------
    // Final Summary
    // --------------------------------------------------
    $display("\n==========================================");
    $display(" LSU_RVX VERIFICATION SUMMARY");
    $display("==========================================");
    $display(" PASS COUNT     = %0d", pass_count);
    $display(" FAIL COUNT     = %0d", fail_count);
    $display(" COVERAGE (%%)   = %0.2f%%", cov.get_coverage());

    if ((fail_count == 0) && (cov.get_coverage() >= 99.9))
      $display("\n >>> LSU VERIFICATION PASSED <<<");
    else
      $display("\n >>> LSU VERIFICATION FAILED <<<");

    $display("==========================================");
    #20;
    $finish;
  end

endmodule
