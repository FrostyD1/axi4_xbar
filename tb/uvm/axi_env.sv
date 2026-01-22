// ============================================================================
// axi_env.sv - AXI4 Crossbar Verification Environment
// ============================================================================

class axi_env #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned M_ID_WIDTH = 4,
    parameter int unsigned S_ID_WIDTH = 5,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends uvm_env;

    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) m_item_t;
    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, S_ID_WIDTH, STRB_WIDTH) s_item_t;

    // ========================================================================
    // Components
    // ========================================================================
    
    // Master Agents
    axi_master_agent #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) m0_agent;
    axi_master_agent #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) m1_agent;

    // Slave Agents
    axi_slave_agent #(ADDR_WIDTH, DATA_WIDTH, S_ID_WIDTH, STRB_WIDTH) s0_agent;
    axi_slave_agent #(ADDR_WIDTH, DATA_WIDTH, S_ID_WIDTH, STRB_WIDTH) s1_agent;

    // Scoreboard
    axi_scoreboard #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) scoreboard;

    // Coverage Collectors
    axi_coverage #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) m0_cov;
    axi_coverage #(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH) m1_cov;

    `uvm_component_param_utils(axi_env#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, S_ID_WIDTH, STRB_WIDTH))

    // ========================================================================
    // Constructor
    // ========================================================================
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // ========================================================================
    // Build Phase
    // ========================================================================
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        // Create Master Agents
        m0_agent = axi_master_agent#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m0_agent", this);
        m1_agent = axi_master_agent#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m1_agent", this);

        // Create Slave Agents
        s0_agent = axi_slave_agent#(ADDR_WIDTH, DATA_WIDTH, S_ID_WIDTH, STRB_WIDTH)::type_id::create("s0_agent", this);
        s1_agent = axi_slave_agent#(ADDR_WIDTH, DATA_WIDTH, S_ID_WIDTH, STRB_WIDTH)::type_id::create("s1_agent", this);

        // Create Scoreboard
        scoreboard = axi_scoreboard#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("scoreboard", this);

        // Create Coverage
        m0_cov = axi_coverage#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m0_cov", this);
        m1_cov = axi_coverage#(ADDR_WIDTH, DATA_WIDTH, M_ID_WIDTH, STRB_WIDTH)::type_id::create("m1_cov", this);
    endfunction

    // ========================================================================
    // End of Elaboration Phase - Set monitor names after all components built
    // ========================================================================
    function void end_of_elaboration_phase(uvm_phase phase);
        super.end_of_elaboration_phase(phase);
        // Set monitor names for debug (must be done after agents' build_phase)
        m0_agent.monitor.mon_name = "M0_MON";
        m1_agent.monitor.mon_name = "M1_MON";
        s0_agent.monitor.mon_name = "S0_MON";
        s1_agent.monitor.mon_name = "S1_MON";
    endfunction

    // ========================================================================
    // Connect Phase
    // ========================================================================
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);

        // Connect M0 monitor to scoreboard
        m0_agent.monitor.w_ap.connect(scoreboard.m0_w_imp);
        m0_agent.monitor.r_ap.connect(scoreboard.m0_r_imp);

        // Connect M1 monitor to scoreboard
        m1_agent.monitor.w_ap.connect(scoreboard.m1_w_imp);
        m1_agent.monitor.r_ap.connect(scoreboard.m1_r_imp);

        // Connect monitors to coverage
        m0_agent.monitor.w_ap.connect(m0_cov.analysis_export);
        m0_agent.monitor.r_ap.connect(m0_cov.analysis_export);
        m1_agent.monitor.w_ap.connect(m1_cov.analysis_export);
        m1_agent.monitor.r_ap.connect(m1_cov.analysis_export);
    endfunction

    // ========================================================================
    // Initialize Slave Memory
    // ========================================================================
    function void init_slave_memory();
        // Initialize S0 memory (0x0000_0000 - 0x3FFF_FFFF)
        s0_agent.init_memory(32'h0000_0000, 1024, 8'h00);
        
        // Initialize S1 memory (0x4000_0000 - 0x7FFF_FFFF)
        s1_agent.init_memory(32'h4000_0000, 1024, 8'h00);
        
        // Also init scoreboard reference memory
        scoreboard.init_ref_memory(32'h0000_0000, 1024, 8'h00);
        scoreboard.init_ref_memory(32'h4000_0000, 1024, 8'h00);
    endfunction

endclass
