// ============================================================================
// axi_uvm_pkg.sv - AXI4 UVM Package
// ============================================================================

package axi_uvm_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    import axi_xbar_pkg::*;

    // Parameters
    parameter int unsigned ADDR_WIDTH = 32;
    parameter int unsigned DATA_WIDTH = 64;
    parameter int unsigned M_ID_WIDTH = 4;
    parameter int unsigned S_ID_WIDTH = 5;
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8;

    // Analysis Imp declarations (must be before scoreboard)
    `uvm_analysis_imp_decl(_m0_w)
    `uvm_analysis_imp_decl(_m0_r)
    `uvm_analysis_imp_decl(_m1_w)
    `uvm_analysis_imp_decl(_m1_r)

    // Include UVM components
    `include "axi_seq_item.sv"
    `include "axi_sequencer.sv"
    `include "axi_master_driver.sv"
    `include "axi_slave_driver.sv"
    `include "axi_monitor.sv"
    `include "axi_master_agent.sv"
    `include "axi_slave_agent.sv"
    `include "axi_scoreboard.sv"
    `include "axi_coverage.sv"
    `include "axi_env.sv"
    `include "axi_sequences.sv"

endpackage
