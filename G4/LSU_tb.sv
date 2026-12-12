`timescale 1ns/1ps

module tb_lsu;

  // --------------------------------------------------
  // Clock / Reset
  // --------------------------------------------------
  logic clk;
  logic rst;

  initial begin
    clk = 0;
    forever #5 clk = ~clk;
  end

  // --------------------------------------------------
  // DUT Signals
  // --------------------------------------------------
  logic         data_req_o;
  logic         data_gnt_i;
  logic         data_rvalid_i;

  logic [31:0]  data_addr_o;
  logic         data_we_o;
  logic [3:0]   data_be_o;
  logic [31:0]  data_wdata_o;
  logic [31:0]  data_rdata_i;

  logic         lsu_we_i;
  logic [1:0]   lsu_type_i;
  logic [31:0]  lsu_wdata_i;
  logic         lsu_sign_ext_i;
  logic         lsu_req_i;
  logic [31:0]  adder_result_ex_i;

  logic [31:0]  lsu_rdata_o;
  logic         lsu_rdata_valid_o;
  logic         busy_o;

  // --------------------------------------------------
  // DUT
  // --------------------------------------------------
  LSU_RVX dut (
    .clk(clk),
    .rst(rst),

    .data_req_o(data_req_o),
    .data_gnt_i(data_gnt_i),
    .data_rvalid_i(data_rvalid_i),

    .data_addr_o(data_addr_o),
    .data_we_o(data_we_o),
    .data_be_o(data_be_o),
    .data_wdata_o(data_wdata_o),
    .data_rdata_i(data_rdata_i),

    .lsu_we_i(lsu_we_i),
    .lsu_type_i(lsu_type_i),
    .lsu_wdata_i(lsu_wdata_i),
    .lsu_sign_ext_i(lsu_sign_ext_i),
    .lsu_req_i(lsu_req_i),
    .adder_result_ex_i(adder_result_ex_i),

    .lsu_rdata_o(lsu_rdata_o),
    .lsu_rdata_valid_o(lsu_rdata_valid_o),
    .busy_o(busy_o)
  );

  integer pass_count = 0;
  integer fail_count = 0;

  // Coverage Counters

  integer cov_sw  = 0;
  integer cov_sh  = 0;
  integer cov_sb  = 0;

  integer cov_lw  = 0;
  integer cov_lh  = 0;
  integer cov_lb  = 0;
  integer cov_lhu = 0;
  integer cov_lbu = 0;

  integer cov_mis_lw1 = 0;
  integer cov_mis_lw2 = 0;
  integer cov_mis_lw3 = 0;
  integer cov_mis_lh3 = 0;

  integer cov_delayed_grant  = 0;
  integer cov_delayed_rvalid = 0;

  // --------------------------------------------------
  // Memory Model
  // --------------------------------------------------
  reg [7:0] mem [0:1023];

  integer i;

  initial begin
    for(i=0;i<1024;i=i+1)
      mem[i] = i[7:0];
  end

  // --------------------------------------------------
  // Grant / Rvalid Tasks
  // --------------------------------------------------

  task automatic give_grant;
  begin
    @(posedge clk);
    data_gnt_i <= 1;
    @(posedge clk);
    data_gnt_i <= 0;
  end
  endtask

  task automatic give_rvalid(input [31:0] data);
  begin
    @(posedge clk);
    data_rdata_i  <= data;
    data_rvalid_i <= 1;

    @(posedge clk);
    data_rvalid_i <= 0;
  end
  endtask

  // --------------------------------------------------
  // Start Request
  // --------------------------------------------------

  task automatic start_req(
    input logic we,
    input logic [1:0] typ,
    input logic sign_ext,
    input logic [31:0] addr,
    input logic [31:0] wdata
  );
  begin
    @(posedge clk);

    lsu_req_i         <= 1;
    lsu_we_i          <= we;
    lsu_type_i        <= typ;
    lsu_sign_ext_i    <= sign_ext;
    adder_result_ex_i <= addr;
    lsu_wdata_i       <= wdata;

    @(posedge clk);
    lsu_req_i <= 0;
  end
  endtask

  // --------------------------------------------------
  // Reset
  // --------------------------------------------------

  task automatic reset_dut;
  begin
    rst = 0;

    data_gnt_i = 0;
    data_rvalid_i = 0;

    lsu_req_i = 0;
    lsu_we_i = 0;
    lsu_type_i = 0;
    lsu_wdata_i = 0;
    lsu_sign_ext_i = 0;
    adder_result_ex_i = 0;

    repeat(5) @(posedge clk);

    rst = 1;

    repeat(2) @(posedge clk);
  end
  endtask
  task automatic check_be;

  input [3:0] expected;
  input [255:0] testname;

  begin

      @(posedge clk);

      if(data_be_o === expected)
      begin
          pass_count++;

          $display(
          "[PASS] %s  BE=%b",
          testname,
          data_be_o);
      end
      else
      begin
          fail_count++;

          $display(
          "[FAIL] %s  Expected BE=%b Actual=%b",
          testname,
          expected,
          data_be_o);
      end

  end

  endtask

  task automatic check_result;

  input [31:0] expected;
  input [255:0] testname;

  begin

      wait(lsu_rdata_valid_o);

      if(lsu_rdata_o === expected)
      begin
          pass_count++;

          $display(
          "[PASS] %s  Expected=%h  Actual=%h",
          testname,
          expected,
          lsu_rdata_o);
      end
      else
      begin
          fail_count++;

          $display(
          "[FAIL] %s  Expected=%h  Actual=%h",
          testname,
          expected,
          lsu_rdata_o);
      end

  end

  endtask

  // --------------------------------------------------
  // Tests
  // --------------------------------------------------

  initial begin

    reset_dut();

    //--------------------------------------------------
    // 1. SW aligned
    //--------------------------------------------------
    $display("\nTEST1 : SW aligned");

    start_req(1,2'b00,0,32'h100,32'hDEADBEEF);

    fork
    begin
        give_grant();
    end
    begin
        check_be(
            4'b1111,
            "SW_ALIGNED"
        );
    end
    join

    cov_sw++;

    //--------------------------------------------------
    // 2. SH aligned
    //--------------------------------------------------
    $display("\nTEST2 : SH aligned");

    start_req(1,2'b01,0,32'h100,32'hABCD);

    fork
    begin
        give_grant();
    end
    begin
        check_be(
            4'b0011,
            "SH_ALIGNED"
        );
    end
    join

    cov_sh++;

    //--------------------------------------------------
    // 3. SB aligned
    //--------------------------------------------------
    $display("\nTEST3 : SB aligned");

    start_req(1,2'b10,0,32'h100,32'hAA);

    fork
    begin
        give_grant();
    end
    begin
        check_be(
            4'b0001,
            "SB_ALIGNED"
        );
    end
    join

    cov_sb++;

    //--------------------------------------------------
    // 4. LW aligned
    //--------------------------------------------------
    $display("\nTEST4 : LW aligned");

    start_req(0,2'b00,0,32'h100,0);

    give_grant();

    fork
    begin
        give_rvalid(32'h11223344);
    end
    begin
        check_result(
            32'h11223344,
            "LW_ALIGNED"
        );
    end
    join

    cov_lw++;

    //--------------------------------------------------
    // 5. LH aligned
    //--------------------------------------------------
    $display("\nTEST5 : LH aligned");

    start_req(0,2'b01,1,32'h100,0);

    give_grant();

    fork
    begin
        give_rvalid(32'h11223344);
    end
    begin
        check_result(
            32'h00003344,
            "LH_ALIGNED"
        );
    end
    join

    cov_lh++;

    //--------------------------------------------------
    // 6. LB aligned
    //--------------------------------------------------
    $display("\nTEST6 : LB aligned");

    start_req(0,2'b10,1,32'h100,0);

    give_grant();

    fork
    begin
        give_rvalid(32'h11223344);
    end
    begin
        check_result(
            32'h00000044,
            "LB_ALIGNED"
        );
    end
    join

    cov_lb++;

    //--------------------------------------------------
    // 7. LBU
    //--------------------------------------------------
    $display("\nTEST7 : LBU");

    start_req(0,2'b10,0,32'h100,0);
    
    give_grant();

    fork
    begin
        give_rvalid(32'h00000080);
    end
    begin
        check_result(
            32'h00000080,
            "LBU"
        );
    end
    join

    cov_lbu++;

    //--------------------------------------------------
    // 8. LHU
    //--------------------------------------------------
    $display("\nTEST8 : LHU");

    start_req(0,2'b01,0,32'h100,0);
    
    give_grant();

    fork
    begin
        give_rvalid(32'h00008000);
    end
    begin
        check_result(
            32'h00008000,
            "LHU"
        );
    end
    join

    cov_lhu++;

    //--------------------------------------------------
    // 9. Misaligned LW offset 1
    //--------------------------------------------------
    $display("\nTEST9 : LW offset1");

    start_req(0,2'b00,0,32'h101,0);

    give_grant();
    give_grant();

    
    fork
    begin
        give_rvalid(32'h44332211);
        give_rvalid(32'h88776655);
    end
    begin
        check_result(
            32'h55443322,
            "MIS_LW_OFF1"
        );
    end
    join

    cov_mis_lw1++;

    //--------------------------------------------------
    // 10. Misaligned LW offset 2
    //--------------------------------------------------
    $display("\nTEST10 : LW offset2");

    start_req(0,2'b00,0,32'h102,0);

    give_grant();
    give_grant();

    fork
    begin
        give_rvalid(32'h44332211);
        give_rvalid(32'h88776655);
    end
    begin
        check_result(
            32'h66554433,
            "MIS_LW_OFF2"
        );
    end
    join

    cov_mis_lw2++;

    //--------------------------------------------------
    // 11. Misaligned LW offset 3
    //--------------------------------------------------
    $display("\nTEST11 : LW offset3");

    start_req(0,2'b00,0,32'h103,0);

    give_grant();
    give_grant();

    fork
    begin
        give_rvalid(32'h44332211);
        give_rvalid(32'h88776655);
    end
    begin
        check_result(
            32'h77665544,
            "MIS_LW_OFF3"
        );
    end
    join

    cov_mis_lw3++;

    //--------------------------------------------------
    // 12. Misaligned LH offset 3
    //--------------------------------------------------
    $display("\nTEST12 : LH offset3");

    start_req(0,2'b01,0,32'h103,0);

    give_grant();
    give_grant();

    fork
    begin
        give_rvalid(32'h44332211);
        give_rvalid(32'h88776655);
    end
    begin
        check_result(
            32'h00005544,
            "MIS_LH_OFF3"
        );
    end
    join

    cov_mis_lh3++;

    //--------------------------------------------------
    // 13. Delayed Grant
    //--------------------------------------------------
    $display("\nTEST13 : Delayed Grant");

    start_req(0,2'b00,0,32'h100,0);

    repeat(5) @(posedge clk);

    give_grant();
    give_rvalid(32'hCAFEBABE);
    cov_delayed_grant++;
    //--------------------------------------------------
    // 14. Delayed Rvalid
    //--------------------------------------------------
    $display("\nTEST14 : Delayed Rvalid");

    start_req(0,2'b00,0,32'h100,0);

    give_grant();

    repeat(8) @(posedge clk);

    give_rvalid(32'h12345678);
    cov_delayed_rvalid++;
    //--------------------------------------------------
    $display("\n==========================================");
    $display(" LSU VERIFICATION SUMMARY");
    $display("==========================================");

    $display("PASS COUNT = %0d", pass_count);
    $display("FAIL COUNT = %0d", fail_count);

    $display("\nCoverage Results");

    $display("SW  = %0d", cov_sw);
    $display("SH  = %0d", cov_sh);
    $display("SB  = %0d", cov_sb);

    $display("LW  = %0d", cov_lw);
    $display("LH  = %0d", cov_lh);
    $display("LB  = %0d", cov_lb);

    $display("LHU = %0d", cov_lhu);
    $display("LBU = %0d", cov_lbu);

    $display("MIS_LW1 = %0d", cov_mis_lw1);
    $display("MIS_LW2 = %0d", cov_mis_lw2);
    $display("MIS_LW3 = %0d", cov_mis_lw3);

    $display("MIS_LH3 = %0d", cov_mis_lh3);

    $display("DELAY_GRANT  = %0d", cov_delayed_grant);
    $display("DELAY_RVALID = %0d", cov_delayed_rvalid);

    if(fail_count == 0)
        $display("\nLSU VERIFICATION PASSED");
    else
        $display("\nLSU VERIFICATION FAILED");

    $display("==========================================");
    #100;
    $finish;

  end

  // --------------------------------------------------
  // Monitor
  // --------------------------------------------------

  always @(posedge clk) begin

    if(data_req_o)
      $display("[%0t] REQ Addr=%h WE=%0d BE=%b WDATA=%h",
                $time,
                data_addr_o,
                data_we_o,
                data_be_o,
                data_wdata_o);

    if(lsu_rdata_valid_o)
      $display("[%0t] LOAD DATA=%h",
                $time,
                lsu_rdata_o);

  end

endmodule