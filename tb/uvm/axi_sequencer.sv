// ============================================================================
// axi_sequencer.sv - AXI4 Sequencer
// ============================================================================

class axi_sequencer #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends uvm_sequencer #(axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH));

    `uvm_component_param_utils(axi_sequencer#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

endclass
