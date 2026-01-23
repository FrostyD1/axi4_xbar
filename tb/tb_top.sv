// ============================================================================
// tb_top.sv - AXI4 Crossbar Testbench Top
// ============================================================================

`timescale 1ns/1ps

module tb_top;

    import uvm_pkg::*;
    import axi_xbar_pkg::*;
    import axi_uvm_pkg::*;
    
    `include "uvm_macros.svh"
    `include "axi_base_test.sv"
    `include "axi_tests.sv"

    // ========================================================================
    // Parameters
    // ========================================================================
    localparam int unsigned ADDR_WIDTH = 32;
    localparam int unsigned DATA_WIDTH = 64;
    localparam int unsigned M_ID_WIDTH = 4;
    localparam int unsigned S_ID_WIDTH = M_ID_WIDTH + 1;
    localparam int unsigned STRB_WIDTH = DATA_WIDTH / 8;

    localparam int unsigned CLK_PERIOD = 10;  // 100MHz

    // ========================================================================
    // Clock and Reset
    // ========================================================================
    logic clk;
    logic rst_n;

    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    initial begin
        rst_n = 1'b0;
        repeat(20) @(posedge clk);
        rst_n = 1'b1;
        `uvm_info("TB", "Reset released", UVM_MEDIUM)
    end

    // ========================================================================
    // AXI Interfaces
    // ========================================================================
    
    // Master interfaces
    axi_if #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) m0_if (clk, rst_n);
    axi_if #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) m1_if (clk, rst_n);
    
    // Slave interfaces (note: S_ID_WIDTH)
    axi_if #(ADDR_WIDTH, DATA_WIDTH, S_ID_WIDTH, STRB_WIDTH) s0_if (clk, rst_n);
    axi_if #(ADDR_WIDTH, DATA_WIDTH, S_ID_WIDTH, STRB_WIDTH) s1_if (clk, rst_n);

    // ========================================================================
    // DUT Instantiation
    // ========================================================================
    axi_xbar_2x2 #(
        .P_ADDR_WIDTH (ADDR_WIDTH),
        .P_DATA_WIDTH (DATA_WIDTH),
        .P_ID_WIDTH   (M_ID_WIDTH),
        .P_STRB_WIDTH (STRB_WIDTH),
        .P_SID_WIDTH  (S_ID_WIDTH)
    ) u_dut (
        .clk          (clk),
        .rst_n        (rst_n),

        // Master 0
        .m0_awvalid   (m0_if.awvalid),
        .m0_awready   (m0_if.awready),
        .m0_awid      (m0_if.awid),
        .m0_awaddr    (m0_if.awaddr),
        .m0_awlen     (m0_if.awlen),
        .m0_awsize    (m0_if.awsize),
        .m0_awburst   (m0_if.awburst),
        .m0_awlock    (m0_if.awlock),
        .m0_awcache   (m0_if.awcache),
        .m0_awprot    (m0_if.awprot),
        .m0_awqos     (m0_if.awqos),
        .m0_awregion  (m0_if.awregion),

        .m0_wvalid    (m0_if.wvalid),
        .m0_wready    (m0_if.wready),
        .m0_wdata     (m0_if.wdata),
        .m0_wstrb     (m0_if.wstrb),
        .m0_wlast     (m0_if.wlast),

        .m0_bvalid    (m0_if.bvalid),
        .m0_bready    (m0_if.bready),
        .m0_bid       (m0_if.bid),
        .m0_bresp     (m0_if.bresp),

        .m0_arvalid   (m0_if.arvalid),
        .m0_arready   (m0_if.arready),
        .m0_arid      (m0_if.arid),
        .m0_araddr    (m0_if.araddr),
        .m0_arlen     (m0_if.arlen),
        .m0_arsize    (m0_if.arsize),
        .m0_arburst   (m0_if.arburst),
        .m0_arlock    (m0_if.arlock),
        .m0_arcache   (m0_if.arcache),
        .m0_arprot    (m0_if.arprot),
        .m0_arqos     (m0_if.arqos),
        .m0_arregion  (m0_if.arregion),

        .m0_rvalid    (m0_if.rvalid),
        .m0_rready    (m0_if.rready),
        .m0_rid       (m0_if.rid),
        .m0_rdata     (m0_if.rdata),
        .m0_rresp     (m0_if.rresp),
        .m0_rlast     (m0_if.rlast),

        // Master 1
        .m1_awvalid   (m1_if.awvalid),
        .m1_awready   (m1_if.awready),
        .m1_awid      (m1_if.awid),
        .m1_awaddr    (m1_if.awaddr),
        .m1_awlen     (m1_if.awlen),
        .m1_awsize    (m1_if.awsize),
        .m1_awburst   (m1_if.awburst),
        .m1_awlock    (m1_if.awlock),
        .m1_awcache   (m1_if.awcache),
        .m1_awprot    (m1_if.awprot),
        .m1_awqos     (m1_if.awqos),
        .m1_awregion  (m1_if.awregion),

        .m1_wvalid    (m1_if.wvalid),
        .m1_wready    (m1_if.wready),
        .m1_wdata     (m1_if.wdata),
        .m1_wstrb     (m1_if.wstrb),
        .m1_wlast     (m1_if.wlast),

        .m1_bvalid    (m1_if.bvalid),
        .m1_bready    (m1_if.bready),
        .m1_bid       (m1_if.bid),
        .m1_bresp     (m1_if.bresp),

        .m1_arvalid   (m1_if.arvalid),
        .m1_arready   (m1_if.arready),
        .m1_arid      (m1_if.arid),
        .m1_araddr    (m1_if.araddr),
        .m1_arlen     (m1_if.arlen),
        .m1_arsize    (m1_if.arsize),
        .m1_arburst   (m1_if.arburst),
        .m1_arlock    (m1_if.arlock),
        .m1_arcache   (m1_if.arcache),
        .m1_arprot    (m1_if.arprot),
        .m1_arqos     (m1_if.arqos),
        .m1_arregion  (m1_if.arregion),

        .m1_rvalid    (m1_if.rvalid),
        .m1_rready    (m1_if.rready),
        .m1_rid       (m1_if.rid),
        .m1_rdata     (m1_if.rdata),
        .m1_rresp     (m1_if.rresp),
        .m1_rlast     (m1_if.rlast),

        // Slave 0
        .s0_awvalid   (s0_if.awvalid),
        .s0_awready   (s0_if.awready),
        .s0_awid      (s0_if.awid),
        .s0_awaddr    (s0_if.awaddr),
        .s0_awlen     (s0_if.awlen),
        .s0_awsize    (s0_if.awsize),
        .s0_awburst   (s0_if.awburst),
        .s0_awlock    (s0_if.awlock),
        .s0_awcache   (s0_if.awcache),
        .s0_awprot    (s0_if.awprot),
        .s0_awqos     (s0_if.awqos),
        .s0_awregion  (s0_if.awregion),

        .s0_wvalid    (s0_if.wvalid),
        .s0_wready    (s0_if.wready),
        .s0_wdata     (s0_if.wdata),
        .s0_wstrb     (s0_if.wstrb),
        .s0_wlast     (s0_if.wlast),

        .s0_bvalid    (s0_if.bvalid),
        .s0_bready    (s0_if.bready),
        .s0_bid       (s0_if.bid),
        .s0_bresp     (s0_if.bresp),

        .s0_arvalid   (s0_if.arvalid),
        .s0_arready   (s0_if.arready),
        .s0_arid      (s0_if.arid),
        .s0_araddr    (s0_if.araddr),
        .s0_arlen     (s0_if.arlen),
        .s0_arsize    (s0_if.arsize),
        .s0_arburst   (s0_if.arburst),
        .s0_arlock    (s0_if.arlock),
        .s0_arcache   (s0_if.arcache),
        .s0_arprot    (s0_if.arprot),
        .s0_arqos     (s0_if.arqos),
        .s0_arregion  (s0_if.arregion),

        .s0_rvalid    (s0_if.rvalid),
        .s0_rready    (s0_if.rready),
        .s0_rid       (s0_if.rid),
        .s0_rdata     (s0_if.rdata),
        .s0_rresp     (s0_if.rresp),
        .s0_rlast     (s0_if.rlast),

        // Slave 1
        .s1_awvalid   (s1_if.awvalid),
        .s1_awready   (s1_if.awready),
        .s1_awid      (s1_if.awid),
        .s1_awaddr    (s1_if.awaddr),
        .s1_awlen     (s1_if.awlen),
        .s1_awsize    (s1_if.awsize),
        .s1_awburst   (s1_if.awburst),
        .s1_awlock    (s1_if.awlock),
        .s1_awcache   (s1_if.awcache),
        .s1_awprot    (s1_if.awprot),
        .s1_awqos     (s1_if.awqos),
        .s1_awregion  (s1_if.awregion),

        .s1_wvalid    (s1_if.wvalid),
        .s1_wready    (s1_if.wready),
        .s1_wdata     (s1_if.wdata),
        .s1_wstrb     (s1_if.wstrb),
        .s1_wlast     (s1_if.wlast),

        .s1_bvalid    (s1_if.bvalid),
        .s1_bready    (s1_if.bready),
        .s1_bid       (s1_if.bid),
        .s1_bresp     (s1_if.bresp),

        .s1_arvalid   (s1_if.arvalid),
        .s1_arready   (s1_if.arready),
        .s1_arid      (s1_if.arid),
        .s1_araddr    (s1_if.araddr),
        .s1_arlen     (s1_if.arlen),
        .s1_arsize    (s1_if.arsize),
        .s1_arburst   (s1_if.arburst),
        .s1_arlock    (s1_if.arlock),
        .s1_arcache   (s1_if.arcache),
        .s1_arprot    (s1_if.arprot),
        .s1_arqos     (s1_if.arqos),
        .s1_arregion  (s1_if.arregion),

        .s1_rvalid    (s1_if.rvalid),
        .s1_rready    (s1_if.rready),
        .s1_rid       (s1_if.rid),
        .s1_rdata     (s1_if.rdata),
        .s1_rresp     (s1_if.rresp),
        .s1_rlast     (s1_if.rlast)
    );

    // ========================================================================
    // UVM Configuration
    // ========================================================================
    initial begin
        // Set interfaces in config_db
        uvm_config_db#(virtual axi_if#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH))::set(null, "uvm_test_top.env.m0_agent*", "vif", m0_if);
        uvm_config_db#(virtual axi_if#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH))::set(null, "uvm_test_top.env.m1_agent*", "vif", m1_if);
        uvm_config_db#(virtual axi_if#(ADDR_WIDTH, DATA_WIDTH, S_ID_WIDTH, STRB_WIDTH))::set(null, "uvm_test_top.env.s0_agent*", "vif", s0_if);
        uvm_config_db#(virtual axi_if#(ADDR_WIDTH, DATA_WIDTH, S_ID_WIDTH, STRB_WIDTH))::set(null, "uvm_test_top.env.s1_agent*", "vif", s1_if);

        // Run test
        run_test();
    end

    // ========================================================================
    // Waveform Dump
    // ========================================================================
    initial begin
        $dumpfile("tb_top.vcd");
        $dumpvars(0, tb_top);
    end

    // ========================================================================
    // Timeout Watchdog
    // ========================================================================
    initial begin
        #1000000ns;  // 1ms timeout
        `uvm_fatal("TB", "Test timeout!")
    end

    // ========================================================================
    // Debug: Monitor M1 AW handshake
    // ========================================================================
    always @(posedge clk) begin
        // Track M0 AW signals for basic_rw_test debugging
        if (rst_n && m0_if.awvalid && $time >= 250 && $time <= 350) begin
            $display("[%0t] DEBUG: M0_AW awvalid=1, awready=%b, s0_awready=%b, aw_block=%b, hs_block_m0=%b, grant[0]=%b",
                     $time, m0_if.awready, s0_if.awready, u_dut.s0_aw_block,
                     u_dut.s0_aw_handshake_block_m0, u_dut.s0_aw_grant[0]);
        end
        // Track M1 AW signals whenever awvalid is high or in relevant time range
        if (rst_n && m1_if.awvalid) begin
            $display("[%0t] DEBUG: M1_AW awvalid=1, awready=%b, aw_block=%b, s0_grant[1]=%b, s0_awready=%b, state=%0d, sel_s0=%b, decode_err=%b, hs_q=%b",
                     $time, m1_if.awready, u_dut.s0_aw_block, u_dut.s0_aw_grant[1],
                     s0_if.awready, u_dut.s0_wr_state, u_dut.m1_aw_sel_s0, u_dut.m1_aw_decode_err,
                     u_dut.s0_aw_handshake_q);
        end
        // Track M1 state change
        if (rst_n && !m1_if.awvalid && $past(m1_if.awvalid)) begin
            $display("[%0t] DEBUG: M1_AW DROPPED! awvalid went 1->0, awready=%b", $time, m1_if.awready);
        end
        // Print after M0 completes to check M1 state (time in ns, display in ps)
        // M0 completes around 665ns, so check from 665 to 750ns
        if (rst_n && $time >= 665 && $time <= 750) begin
            $display("[%0t] DEBUG: POST_M0 m1_awvalid=%b, m1_awready=%b, aw_block=%b, state=%0d, hs_q=%b, s0_grant=%b, s0_awready=%b",
                     $time, m1_if.awvalid, m1_if.awready, u_dut.s0_aw_block, u_dut.s0_wr_state,
                     u_dut.s0_aw_handshake_q, u_dut.s0_aw_grant, s0_if.awready);
        end
        if (rst_n && m1_if.awvalid && m1_if.awready) begin
            $display("[%0t] DEBUG: M1 AW HANDSHAKE! addr=0x%08h", $time, m1_if.awaddr);
        end
    end

    // Debug: Monitor write lock FSM state changes
    logic [1:0] prev_state;
    always @(posedge clk) begin
        if (rst_n) begin
            if (u_dut.s0_wr_state != prev_state) begin
                $display("[%0t] DEBUG: S0 WR_STATE: %0d -> %0d, aw_block=%b",
                         $time, prev_state, u_dut.s0_wr_state, u_dut.s0_aw_block);
            end
            prev_state <= u_dut.s0_wr_state;
        end
    end

    // Debug: Monitor FSM W channel inputs during streaming state
    always @(posedge clk) begin
        if (rst_n && u_dut.s0_wr_state == 2) begin  // WR_STREAMING
            if (u_dut.s0_w_valid_int || s0_if.wvalid) begin
                $display("[%0t] DEBUG: WR_STREAMING - s0_w_valid_int=%b, s0_wready=%b, s0_w_last_int=%b | s0_wvalid=%b, s0_wlast=%b | m0_wvalid=%b, m0_wlast=%b | m0_w_to_s0=%b, w_locked=%b, w_owner=%b",
                         $time,
                         u_dut.s0_w_valid_int, s0_if.wready, u_dut.s0_w_last_int,
                         s0_if.wvalid, s0_if.wlast,
                         m0_if.wvalid, m0_if.wlast,
                         u_dut.m0_w_to_s0, u_dut.s0_w_locked, u_dut.s0_w_owner);
            end
        end
    end

    // Debug: Monitor R channel when slaves have rvalid
    int r_debug_cnt = 0;
    always @(posedge clk) begin
        if (rst_n) begin
            // Print first 5 cycles in time range where s1_rvalid is high
            if (s1_if.rvalid && $time > 10200000 && $time < 10500000 && r_debug_cnt < 5) begin
                $display("[%0t] R_STATE: s1_rvalid=%b s1_rready=%b s1_rid=%h | s1_r_to_m0=%b | m0_src_valid=%b m0_src_rdy=%b | m0_rvalid=%b m0_rready=%b",
                         $time, s1_if.rvalid, s1_if.rready, s1_if.rid,
                         u_dut.s1_r_to_m0,
                         u_dut.m0_r_src_valid, u_dut.m0_r_src_ready,
                         m0_if.rvalid, m0_if.rready);
                r_debug_cnt++;
            end
        end
    end

    // Debug: Track M0 AR requests - handshakes and decode errors
    int m0_ar_sent = 0;
    int m0_ar_to_s0 = 0;
    int m0_ar_to_s1 = 0;
    int m0_ar_decerr = 0;
    always @(posedge clk) begin
        if (rst_n && m0_if.arvalid && m0_if.arready) begin
            m0_ar_sent++;
            if (u_dut.m0_ar_decode_err) begin
                m0_ar_decerr++;
                $display("[%0t] AR_DEBUG: M0 AR DECODE_ERROR! addr=0x%08h id=%h (total sent=%0d, decerr=%0d)",
                         $time, m0_if.araddr, m0_if.arid, m0_ar_sent, m0_ar_decerr);
            end else if (u_dut.m0_ar_sel_s0) begin
                m0_ar_to_s0++;
                $display("[%0t] AR_DEBUG: M0 AR -> S0, addr=0x%08h id=%h (sent=%0d, s0=%0d, s1=%0d)",
                         $time, m0_if.araddr, m0_if.arid, m0_ar_sent, m0_ar_to_s0, m0_ar_to_s1);
            end else if (u_dut.m0_ar_sel_s1) begin
                m0_ar_to_s1++;
                $display("[%0t] AR_DEBUG: M0 AR -> S1, addr=0x%08h id=%h grant=%b s1_arvalid=%b s1_arid=%h s1_araddr=%h (sent=%0d)",
                         $time, m0_if.araddr, m0_if.arid,
                         u_dut.s1_ar_grant, s1_if.arvalid, s1_if.arid, s1_if.araddr, m0_ar_sent);
            end
        end
    end

    // Debug: Track M1 AR requests - handshakes and decode errors
    int m1_ar_sent = 0;
    int m1_ar_to_s0 = 0;
    int m1_ar_to_s1 = 0;
    int m1_ar_decerr = 0;
    always @(posedge clk) begin
        if (rst_n && m1_if.arvalid && m1_if.arready) begin
            m1_ar_sent++;
            if (u_dut.m1_ar_decode_err) begin
                m1_ar_decerr++;
                $display("[%0t] AR_DEBUG: M1 AR DECODE_ERROR! addr=0x%08h id=%h (total sent=%0d, decerr=%0d)",
                         $time, m1_if.araddr, m1_if.arid, m1_ar_sent, m1_ar_decerr);
            end else if (u_dut.m1_ar_sel_s0) begin
                m1_ar_to_s0++;
                $display("[%0t] AR_DEBUG: M1 AR -> S0, addr=0x%08h id=%h (sent=%0d, s0=%0d, s1=%0d)",
                         $time, m1_if.araddr, m1_if.arid, m1_ar_sent, m1_ar_to_s0, m1_ar_to_s1);
            end else if (u_dut.m1_ar_sel_s1) begin
                m1_ar_to_s1++;
                $display("[%0t] AR_DEBUG: M1 AR -> S1, addr=0x%08h id=%h grant=%b s1_arvalid=%b s1_arid=%h s1_araddr=%h (sent=%0d)",
                         $time, m1_if.araddr, m1_if.arid,
                         u_dut.s1_ar_grant, s1_if.arvalid, s1_if.arid, s1_if.araddr, m1_ar_sent);
            end
        end
    end

    // Debug: Track when both M0 and M1 request S1 AR simultaneously
    always @(posedge clk) begin
        if (rst_n && u_dut.s1_ar_req[0] && u_dut.s1_ar_req[1]) begin
            $display("[%0t] AR_CONFLICT: Both M0 and M1 request S1! grant=%b m0_araddr=%h m1_araddr=%h s1_araddr=%h",
                     $time, u_dut.s1_ar_grant, m0_if.araddr, m1_if.araddr, s1_if.araddr);
        end
    end

    // Debug: Track S0/S1 AR arrivals from M1
    int s0_ar_from_m1 = 0;
    int s1_ar_from_m1 = 0;
    always @(posedge clk) begin
        if (rst_n) begin
            if (s0_if.arvalid && s0_if.arready && s0_if.arid[S_ID_WIDTH-1]) begin
                s0_ar_from_m1++;
            end
            if (s1_if.arvalid && s1_if.arready && s1_if.arid[S_ID_WIDTH-1]) begin
                s1_ar_from_m1++;
            end
        end
    end

    // Debug: Track slave R responses
    int s0_r_sent = 0;
    int s1_r_sent = 0;
    always @(posedge clk) begin
        if (rst_n) begin
            if (s0_if.rvalid && s0_if.rready && s0_if.rlast) begin
                s0_r_sent++;
            end
            if (s1_if.rvalid && s1_if.rready && s1_if.rlast) begin
                s1_r_sent++;
            end
        end
    end

    // Print summary at end of simulation
    final begin
        $display("=== AR DEBUG SUMMARY ===");
        $display("M0: AR sent=%0d, to_S0=%0d, to_S1=%0d, decerr=%0d",
                 m0_ar_sent, m0_ar_to_s0, m0_ar_to_s1, m0_ar_decerr);
        $display("M1: AR sent=%0d, to_S0=%0d, to_S1=%0d, decerr=%0d",
                 m1_ar_sent, m1_ar_to_s0, m1_ar_to_s1, m1_ar_decerr);
        $display("Slaves: S0 from M1=%0d, S1 from M1=%0d", s0_ar_from_m1, s1_ar_from_m1);
        $display("R responses: S0=%0d, S1=%0d", s0_r_sent, s1_r_sent);
    end

endmodule
