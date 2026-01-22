// ============================================================================
// axi_slave_agent.sv - AXI4 Slave Agent
// ============================================================================

class axi_slave_agent #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 5,    // Slave侧ID宽度
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends uvm_agent;

    // Components
    axi_slave_driver    #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) driver;
    axi_monitor         #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) monitor;

    // Configuration
    uvm_active_passive_enum is_active = UVM_ACTIVE;

    `uvm_component_param_utils_begin(axi_slave_agent#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))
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
            driver = axi_slave_driver#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH)::type_id::create("driver", this);
        end
    endfunction

    // ========================================================================
    // Memory Access Functions (delegate to driver)
    // ========================================================================
    function void write_memory(bit [ADDR_WIDTH-1:0] addr, bit [7:0] data);
        if (driver != null) driver.write_memory(addr, data);
    endfunction

    function bit [7:0] read_memory(bit [ADDR_WIDTH-1:0] addr);
        if (driver != null) return driver.read_memory(addr);
        return 8'hXX;
    endfunction

    function void init_memory(bit [ADDR_WIDTH-1:0] start_addr, int unsigned size, bit [7:0] init_val = 8'h00);
        if (driver != null) driver.init_memory(start_addr, size, init_val);
    endfunction

endclass
