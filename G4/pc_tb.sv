`timescale 1ns/1ps

// ======================================================
// INTERFACE
// ======================================================
interface pc_if(input logic clk);
    logic rst;
    logic pc_stall;
    logic [1:0] pcsrc;
    logic [31:0] branch_addr;
    logic [31:0] alu_result;

    logic [31:0] pc_out;
    logic [31:0] pc_plus4;
    logic [31:0] pc_in;
endinterface


// ======================================================
// PACKET
// ======================================================
class pc_packet;
    rand bit pc_stall;
    rand bit [1:0] pcsrc;
    rand bit [31:0] branch_addr;
    rand bit [31:0] alu_result;
endclass


// ======================================================
// GENERATOR
// ======================================================
class generator;
    mailbox gen2drv;

    function new(mailbox gen2drv);
        this.gen2drv = gen2drv;
    endfunction

    task run();
        repeat (30) begin
            pc_packet pkt = new();
            assert(pkt.randomize());
            gen2drv.put(pkt);
        end
    endtask
endclass


// ======================================================
// DRIVER
// ======================================================
class driver;
    virtual pc_if vif;
    mailbox gen2drv;

    function new(virtual pc_if vif, mailbox gen2drv);
        this.vif = vif;
        this.gen2drv = gen2drv;
    endfunction

    task run();
        pc_packet pkt;
        forever begin
            gen2drv.get(pkt);
            @(posedge vif.clk);

            vif.pcsrc       <= pkt.pcsrc;
            vif.pc_stall    <= pkt.pc_stall;
            vif.branch_addr <= pkt.branch_addr;
            vif.alu_result  <= pkt.alu_result;
        end
    endtask
endclass


// ======================================================
// MONITOR INPUT
// ======================================================
class monitor_in;
    virtual pc_if vif;
    mailbox mon2ref;

    function new(virtual pc_if vif, mailbox mon2ref);
        this.vif = vif;
        this.mon2ref = mon2ref;
    endfunction

    task run();
        pc_packet pkt;
        forever begin
            @(posedge vif.clk);

            pkt = new();
            pkt.pcsrc       = vif.pcsrc;
            pkt.pc_stall    = vif.pc_stall;
            pkt.branch_addr = vif.branch_addr;
            pkt.alu_result  = vif.alu_result;

            mon2ref.put(pkt);
        end
    endtask
endclass


// ======================================================
// MONITOR OUTPUT
// ======================================================
class monitor_out;
    virtual pc_if vif;
    mailbox mon2sb;

    function new(virtual pc_if vif, mailbox mon2sb);
        this.vif = vif;
        this.mon2sb = mon2sb;
    endfunction

    task run();
        forever begin
            @(posedge vif.clk);
            mon2sb.put(vif.pc_out);
        end
    endtask
endclass


// ======================================================
// REFERENCE MODEL (FINAL FIXED)
// ======================================================
class reference_model;

    virtual pc_if vif;   // ⭐ FIX
    mailbox mon2ref;
    mailbox ref2sb;

    logic [31:0] expected_pc;
    logic [31:0] next_pc;

    function new(virtual pc_if vif, mailbox mon2ref, mailbox ref2sb);
        this.vif = vif;               // ⭐ FIX
        this.mon2ref = mon2ref;
        this.ref2sb  = ref2sb;
        expected_pc  = 0;
    endfunction

    task run();
        pc_packet pkt;

        forever begin
            @(posedge vif.clk);   // ⭐ cycle alignment

            mon2ref.get(pkt);

            if (vif.rst) begin
                expected_pc = 0;
            end
            else begin
                case(pkt.pcsrc)
                    2'b10: next_pc = pkt.alu_result;
                    2'b01: next_pc = pkt.branch_addr;
                    default: next_pc = expected_pc + 4;
                endcase

                if (!pkt.pc_stall)
                    expected_pc = next_pc;
            end

            ref2sb.put(expected_pc);
        end
    endtask

endclass


// ======================================================
// SCOREBOARD (FINAL FIXED)
// ======================================================
class scoreboard;

    mailbox ref2sb;
    mailbox mon2sb;

    function new(mailbox ref2sb, mailbox mon2sb);
        this.ref2sb = ref2sb;
        this.mon2sb = mon2sb;
    endfunction

    task run();
        logic [31:0] exp, act;
        logic [31:0] exp_q[$];

        forever begin
            ref2sb.get(exp);
            exp_q.push_back(exp);

            mon2sb.get(act);

            // ⭐ strict 1-cycle alignment
            if (exp_q.size() > 1) begin
                exp = exp_q.pop_front();

                if (exp !== act)
                    $display("❌ ERROR: Expected=%h Actual=%h", exp, act);
                else
                    $display("✅ PASS: PC=%h", act);
            end
        end
    endtask

endclass


// ======================================================
// TOP TESTBENCH
// ======================================================
module tb;

    logic clk;
    pc_if vif(clk);

// 	initial begin
// 	    $dumpfile("dump.vcd");   // file name
// 	    $dumpvars(0, tb);        // dump all signals in tb
// 	end
    program_counter PC (
        .clk(clk),
        .rst(vif.rst),
        .pc_in(vif.pc_in),
        .pc_out(vif.pc_out)
    );

    pc_adder_mux ADDER (
        .pc_stall(vif.pc_stall),
        .pc(vif.pc_out),
        .pc_plus4(vif.pc_plus4)
    );

    pc_mux MUX (
        .pc_plus4(vif.pc_plus4),
        .branch_addr(vif.branch_addr),
        .alu_result(vif.alu_result),
        .pcsrc(vif.pcsrc),
        .pc_in(vif.pc_in)
    );

    mailbox gen2drv = new();
    mailbox mon2ref = new();
    mailbox ref2sb  = new();
    mailbox mon2sb  = new();

    generator gen;
    driver drv;
    monitor_in mon_in;
    monitor_out mon_out;
    reference_model rm;
    scoreboard sb;

    initial clk = 0;
    always #5 clk = ~clk;

    initial begin
        vif.rst = 1;
        #10;
        vif.rst = 0;
    end

    initial begin
        gen = new(gen2drv);
        drv = new(vif, gen2drv);
        mon_in = new(vif, mon2ref);
        mon_out = new(vif, mon2sb);
        rm = new(vif, mon2ref, ref2sb);   // ⭐ FIX
        sb = new(ref2sb, mon2sb);

        fork
            gen.run();
            drv.run();
            mon_in.run();
            mon_out.run();
            rm.run();
            sb.run();
        join_none

        #1000;
        $display("==== TEST COMPLETE ====");
        $finish;
    end

endmodule