// ============================================================================
// axi_master_agent.sv - AXI4 Master Agent
// ============================================================================

class axi_master_agent #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends uvm_agent;

    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) item_t;

    // Components
    axi_master_driver   #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) driver;
    axi_sequencer       #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) sequencer;
    axi_monitor         #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) monitor;

    // Configuration
    uvm_active_passive_enum is_active = UVM_ACTIVE;

    `uvm_component_param_utils_begin(axi_master_agent#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))
        `uvm_field_enum(uvm_active_passive_enum, is_active, UVM_ALL_ON)
    `uvm_component_utils_end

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

        // Always create monitor
        monitor = axi_monitor#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH)::type_id::create("monitor", this);

        if (is_active == UVM_ACTIVE) begin
            driver    = axi_master_driver#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH)::type_id::create("driver", this);
            sequencer = axi_sequencer#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH)::type_id::create("sequencer", this);
        end
    endfunction

    // ========================================================================
    // Connect Phase
    // ========================================================================
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);

        if (is_active == UVM_ACTIVE) begin
            driver.seq_item_port.connect(sequencer.seq_item_export);
        end
    endfunction

endclass
