// ============================================================================
// axi_tests.sv - AXI4 Crossbar Test Cases
// ============================================================================

// ============================================================================
// Test 1: Basic Single Read/Write
// ============================================================================
class axi_basic_rw_test extends axi_base_test;

    `uvm_component_utils(axi_basic_rw_test)

    function new(string name = "axi_basic_rw_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_test_sequence();
        axi_single_write_seq #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) wr_seq;
        axi_single_read_seq  #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) rd_seq;
        
        `uvm_info("TEST", "===== Basic Read/Write Test =====", UVM_NONE)
        
        // M0 -> S0 Write
        wr_seq = axi_single_write_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("wr_seq");
        wr_seq.addr = 32'h0000_1000;
        wr_seq.id = 4'h1;
        wr_seq.data = 64'hDEAD_BEEF_CAFE_BABE;
        wr_seq.start(env.m0_agent.sequencer);
        
        #50ns;
        
        // M0 -> S0 Read back
        rd_seq = axi_single_read_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("rd_seq");
        rd_seq.addr = 32'h0000_1000;
        rd_seq.id = 4'h1;
        rd_seq.start(env.m0_agent.sequencer);
        
        #50ns;
        
        // M1 -> S1 Write
        wr_seq = axi_single_write_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("wr_seq");
        wr_seq.addr = 32'h4000_2000;
        wr_seq.id = 4'h2;
        wr_seq.data = 64'h1234_5678_ABCD_EF00;
        wr_seq.start(env.m1_agent.sequencer);
        
        #50ns;
        
        // M1 -> S1 Read back
        rd_seq = axi_single_read_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("rd_seq");
        rd_seq.addr = 32'h4000_2000;
        rd_seq.id = 4'h2;
        rd_seq.start(env.m1_agent.sequencer);
        
        `uvm_info("TEST", "Basic Read/Write Test Complete", UVM_NONE)
    endtask

endclass

// ============================================================================
// Test 2: Cross Routing (M0->S1, M1->S0)
// ============================================================================
class axi_cross_route_test extends axi_base_test;

    `uvm_component_utils(axi_cross_route_test)

    function new(string name = "axi_cross_route_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_test_sequence();
        axi_write_read_seq #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) wr_rd_seq;
        
        `uvm_info("TEST", "===== Cross Routing Test =====", UVM_NONE)
        
        // M0 -> S1
        wr_rd_seq = axi_write_read_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m0_s1_seq");
        wr_rd_seq.addr = 32'h4000_1000;
        wr_rd_seq.id = 4'h3;
        wr_rd_seq.len = 3;
        wr_rd_seq.start(env.m0_agent.sequencer);
        
        #100ns;
        
        // M1 -> S0
        wr_rd_seq = axi_write_read_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m1_s0_seq");
        wr_rd_seq.addr = 32'h0000_2000;
        wr_rd_seq.id = 4'h4;
        wr_rd_seq.len = 3;
        wr_rd_seq.start(env.m1_agent.sequencer);
        
        `uvm_info("TEST", "Cross Routing Test Complete", UVM_NONE)
    endtask

endclass

// ============================================================================
// Test 3: Arbitration Contention (Both masters write to S0)
// ============================================================================
class axi_arbitration_test extends axi_base_test;

    `uvm_component_utils(axi_arbitration_test)

    function new(string name = "axi_arbitration_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_test_sequence();
        axi_concurrent_write_seq #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) m0_seq, m1_seq;
        
        `uvm_info("TEST", "===== Arbitration Contention Test =====", UVM_NONE)
        
        // Both masters write to S0 concurrently
        fork
            begin
                m0_seq = axi_concurrent_write_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m0_seq");
                m0_seq.base_addr = 32'h0000_1000;
                m0_seq.num_writes = 10;
                m0_seq.start(env.m0_agent.sequencer);
            end
            begin
                m1_seq = axi_concurrent_write_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m1_seq");
                m1_seq.base_addr = 32'h0000_5000;  // 不同地址避免数据冲突
                m1_seq.num_writes = 10;
                m1_seq.start(env.m1_agent.sequencer);
            end
        join
        
        `uvm_info("TEST", "Arbitration Test Complete", UVM_NONE)
    endtask

endclass

// ============================================================================
// Test 4: Burst Transactions
// ============================================================================
class axi_burst_test extends axi_base_test;

    `uvm_component_utils(axi_burst_test)

    function new(string name = "axi_burst_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_test_sequence();
        axi_burst_write_seq #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) bwr_seq;
        axi_burst_read_seq  #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) brd_seq;
        
        `uvm_info("TEST", "===== Burst Transaction Test =====", UVM_NONE)
        
        // INCR burst write
        bwr_seq = axi_burst_write_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("incr_wr");
        bwr_seq.addr = 32'h0000_3000;
        bwr_seq.id = 4'h5;
        bwr_seq.len = 7;  // 8 beats
        bwr_seq.burst = 2'b01;  // INCR
        bwr_seq.start(env.m0_agent.sequencer);
        
        #100ns;
        
        // INCR burst read back
        brd_seq = axi_burst_read_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("incr_rd");
        brd_seq.addr = 32'h0000_3000;
        brd_seq.id = 4'h5;
        brd_seq.len = 7;
        brd_seq.burst = 2'b01;
        brd_seq.start(env.m0_agent.sequencer);
        
        #100ns;
        
        // WRAP burst write
        bwr_seq = axi_burst_write_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("wrap_wr");
        bwr_seq.addr = 32'h4000_4000;
        bwr_seq.id = 4'h6;
        bwr_seq.len = 3;  // 4 beats
        bwr_seq.burst = 2'b10;  // WRAP
        bwr_seq.start(env.m1_agent.sequencer);
        
        #100ns;
        
        // FIXED burst write
        bwr_seq = axi_burst_write_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("fixed_wr");
        bwr_seq.addr = 32'h0000_4000;
        bwr_seq.id = 4'h7;
        bwr_seq.len = 3;  // 4 beats
        bwr_seq.burst = 2'b00;  // FIXED
        bwr_seq.start(env.m0_agent.sequencer);
        
        `uvm_info("TEST", "Burst Transaction Test Complete", UVM_NONE)
    endtask

endclass

// ============================================================================
// Test 5: Write Lock Test
// ============================================================================
class axi_write_lock_test extends axi_base_test;

    `uvm_component_utils(axi_write_lock_test)

    function new(string name = "axi_write_lock_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_test_sequence();
        axi_burst_write_seq #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) m0_wr, m1_wr;
        
        `uvm_info("TEST", "===== Write Lock Test =====", UVM_NONE)
        
        // M0 starts a long burst, M1 tries to access same slave
        // M1 should be blocked until M0's WLAST
        fork
            begin
                m0_wr = axi_burst_write_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m0_wr");
                m0_wr.addr = 32'h0000_6000;
                m0_wr.id = 4'h8;
                m0_wr.len = 15;  // 16 beats - long burst
                m0_wr.burst = 2'b01;
                m0_wr.start(env.m0_agent.sequencer);
            end
            begin
                // Small delay then M1 tries
                #20ns;
                m1_wr = axi_burst_write_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m1_wr");
                m1_wr.addr = 32'h0000_7000;
                m1_wr.id = 4'h9;
                m1_wr.len = 3;
                m1_wr.burst = 2'b01;
                m1_wr.start(env.m1_agent.sequencer);
            end
        join
        
        `uvm_info("TEST", "Write Lock Test Complete", UVM_NONE)
    endtask

endclass

// ============================================================================
// Test 6: Response Merge Test
// ============================================================================
class axi_resp_merge_test extends axi_base_test;

    `uvm_component_utils(axi_resp_merge_test)

    function new(string name = "axi_resp_merge_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_test_sequence();
        axi_burst_read_seq #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) rd_seq;
        
        `uvm_info("TEST", "===== Response Merge Test =====", UVM_NONE)
        
        // M0 issues reads to both S0 and S1, responses should merge correctly
        fork
            begin
                rd_seq = axi_burst_read_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("rd_s0");
                rd_seq.addr = 32'h0000_1000;
                rd_seq.id = 4'hA;
                rd_seq.len = 7;
                rd_seq.start(env.m0_agent.sequencer);
            end
            begin
                #10ns;
                rd_seq = axi_burst_read_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("rd_s1");
                rd_seq.addr = 32'h4000_1000;
                rd_seq.id = 4'hB;
                rd_seq.len = 7;
                rd_seq.start(env.m0_agent.sequencer);
            end
        join
        
        `uvm_info("TEST", "Response Merge Test Complete", UVM_NONE)
    endtask

endclass

// ============================================================================
// Test 7: Random Stress Test
// ============================================================================
class axi_random_test extends axi_base_test;

    `uvm_component_utils(axi_random_test)

    function new(string name = "axi_random_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_test_sequence();
        axi_random_seq #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) rand_seq;
        
        `uvm_info("TEST", "===== Random Stress Test =====", UVM_NONE)
        
        fork
            begin
                rand_seq = axi_random_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m0_rand");
                rand_seq.num_txns = 50;
                rand_seq.start(env.m0_agent.sequencer);
            end
            begin
                rand_seq = axi_random_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m1_rand");
                rand_seq.num_txns = 50;
                rand_seq.start(env.m1_agent.sequencer);
            end
        join
        
        `uvm_info("TEST", "Random Stress Test Complete", UVM_NONE)
    endtask

endclass

// ============================================================================
// Test 8: Decode Error Test
// ============================================================================
class axi_decerr_test extends axi_base_test;

    `uvm_component_utils(axi_decerr_test)

    function new(string name = "axi_decerr_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_test_sequence();
        axi_decerr_seq #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) err_seq;
        
        `uvm_info("TEST", "===== Decode Error Test =====", UVM_NONE)
        
        err_seq = axi_decerr_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("err_seq");
        err_seq.start(env.m0_agent.sequencer);
        
        `uvm_info("TEST", "Decode Error Test Complete", UVM_NONE)
    endtask

endclass

// ============================================================================
// Test 9: Full Regression Test
// ============================================================================
class axi_regression_test extends axi_base_test;

    `uvm_component_utils(axi_regression_test)

    function new(string name = "axi_regression_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_test_sequence();
        `uvm_info("TEST", "===== Full Regression Test =====", UVM_NONE)
        
        // Run all test sequences
        run_basic_rw();
        run_cross_route();
        run_arbitration();
        run_burst();
        run_write_lock();
        run_resp_merge();
        run_random();
        
        `uvm_info("TEST", "Full Regression Test Complete", UVM_NONE)
    endtask

    task run_basic_rw();
        axi_single_write_seq #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) wr_seq;
        axi_single_read_seq  #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) rd_seq;
        
        wr_seq = axi_single_write_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("wr_seq");
        wr_seq.addr = 32'h0000_1000;
        wr_seq.start(env.m0_agent.sequencer);
        
        rd_seq = axi_single_read_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("rd_seq");
        rd_seq.addr = 32'h0000_1000;
        rd_seq.start(env.m0_agent.sequencer);
        
        #100ns;
    endtask

    task run_cross_route();
        axi_write_read_seq #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) seq;
        
        seq = axi_write_read_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("cross_seq");
        seq.addr = 32'h4000_2000;
        seq.len = 3;
        seq.start(env.m0_agent.sequencer);
        
        #100ns;
    endtask

    task run_arbitration();
        axi_concurrent_write_seq #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) m0_seq, m1_seq;
        
        fork
            begin
                m0_seq = axi_concurrent_write_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m0_seq");
                m0_seq.base_addr = 32'h0000_3000;
                m0_seq.num_writes = 5;
                m0_seq.start(env.m0_agent.sequencer);
            end
            begin
                m1_seq = axi_concurrent_write_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m1_seq");
                m1_seq.base_addr = 32'h0000_4000;
                m1_seq.num_writes = 5;
                m1_seq.start(env.m1_agent.sequencer);
            end
        join
        
        #100ns;
    endtask

    task run_burst();
        axi_burst_write_seq #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) bwr_seq;
        
        bwr_seq = axi_burst_write_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("bwr_seq");
        bwr_seq.addr = 32'h0000_5000;
        bwr_seq.len = 7;
        bwr_seq.burst = 2'b01;
        bwr_seq.start(env.m0_agent.sequencer);
        
        #100ns;
    endtask

    task run_write_lock();
        axi_burst_write_seq #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) m0_wr, m1_wr;
        
        fork
            begin
                m0_wr = axi_burst_write_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m0_wr");
                m0_wr.addr = 32'h0000_6000;
                m0_wr.len = 15;
                m0_wr.start(env.m0_agent.sequencer);
            end
            begin
                #10ns;
                m1_wr = axi_burst_write_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m1_wr");
                m1_wr.addr = 32'h0000_7000;
                m1_wr.len = 3;
                m1_wr.start(env.m1_agent.sequencer);
            end
        join
        
        #100ns;
    endtask

    task run_resp_merge();
        axi_burst_read_seq #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) rd_seq;
        
        fork
            begin
                rd_seq = axi_burst_read_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("rd_s0");
                rd_seq.addr = 32'h0000_1000;
                rd_seq.len = 3;
                rd_seq.start(env.m0_agent.sequencer);
            end
            begin
                rd_seq = axi_burst_read_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("rd_s1");
                rd_seq.addr = 32'h4000_1000;
                rd_seq.len = 3;
                rd_seq.start(env.m0_agent.sequencer);
            end
        join
        
        #100ns;
    endtask

    task run_random();
        axi_random_seq #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) rand_seq;
        
        fork
            begin
                rand_seq = axi_random_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m0_rand");
                rand_seq.num_txns = 20;
                rand_seq.start(env.m0_agent.sequencer);
            end
            begin
                rand_seq = axi_random_seq#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m1_rand");
                rand_seq.num_txns = 20;
                rand_seq.start(env.m1_agent.sequencer);
            end
        join
    endtask

endclass
