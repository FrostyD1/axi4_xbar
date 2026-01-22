// ============================================================================
// axi_base_test.sv - AXI4 Base Test
// ============================================================================

class axi_base_test extends uvm_test;

    // Parameters
    localparam int unsigned ADDR_WIDTH = 32;
    localparam int unsigned DATA_WIDTH = 64;
    localparam int unsigned M_ID_WIDTH = 4;
    localparam int unsigned S_ID_WIDTH = 5;
    localparam int unsigned STRB_WIDTH = DATA_WIDTH / 8;

    // Environment
    axi_env #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, S_ID_WIDTH, STRB_WIDTH) env;

    // Configuration
    int unsigned timeout_cycles = 10000;

    `uvm_component_utils(axi_base_test)

    // ========================================================================
    // Constructor
    // ========================================================================
    function new(string name = "axi_base_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // ========================================================================
    // Build Phase
    // ========================================================================
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        env = axi_env#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, S_ID_WIDTH, STRB_WIDTH)::type_id::create("env", this);
        
        // Set default verbosity
        uvm_top.set_report_verbosity_level_hier(UVM_MEDIUM);
    endfunction

    // ========================================================================
    // End of Elaboration Phase
    // ========================================================================
    function void end_of_elaboration_phase(uvm_phase phase);
        super.end_of_elaboration_phase(phase);
        uvm_top.print_topology();
    endfunction

    // ========================================================================
    // Run Phase
    // ========================================================================
    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        
        // Initialize memories
        env.init_slave_memory();

        // Wait for reset to release (reset releases at ~200ns)
        #250ns;
        
        // Run test (override in derived tests)
        run_test_sequence();
        
        // Drain time
        #500ns;
        
        phase.drop_objection(this);
    endtask

    // ========================================================================
    // Virtual Task: Run Test Sequence (Override in derived tests)
    // ========================================================================
    virtual task run_test_sequence();
        `uvm_info("TEST", "Base test - no sequences", UVM_MEDIUM)
    endtask

    // ========================================================================
    // Report Phase
    // ========================================================================
    function void report_phase(uvm_phase phase);
        uvm_report_server svr;
        int unsigned err_cnt;
        
        super.report_phase(phase);
        
        svr = uvm_report_server::get_server();
        err_cnt = svr.get_severity_count(UVM_ERROR) + svr.get_severity_count(UVM_FATAL);
        
        `uvm_info("TEST", "========================================", UVM_NONE)
        if (err_cnt > 0) begin
            `uvm_info("TEST", $sformatf("TEST FAILED - %0d errors", err_cnt), UVM_NONE)
        end else begin
            `uvm_info("TEST", "TEST PASSED", UVM_NONE)
        end
        `uvm_info("TEST", "========================================", UVM_NONE)
    endfunction

endclass
