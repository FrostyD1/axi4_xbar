// ============================================================================
// axi_coverage.sv - AXI4 Functional Coverage
// ============================================================================

class axi_coverage #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends uvm_subscriber #(axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH));

    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) item_t;

    // Coverage groups
    item_t txn;

    // ========================================================================
    // Burst Coverage
    // ========================================================================
    covergroup cg_burst;
        option.per_instance = 1;

        // Transaction type
        cp_txn_type: coverpoint txn.txn_type {
            bins read  = {item_t::AXI_READ};
            bins write = {item_t::AXI_WRITE};
        }

        // Burst length
        cp_len: coverpoint txn.len {
            bins single      = {0};
            bins short_2     = {1};
            bins short_4     = {[2:3]};
            bins medium_8    = {[4:7]};
            bins medium_16   = {[8:15]};
            bins long_32     = {[16:31]};
            bins long_64     = {[32:63]};
            bins long_128    = {[64:127]};
            bins max_256     = {[128:255]};
        }

        // Burst type
        cp_burst: coverpoint txn.burst {
            bins fixed = {2'b00};
            bins incr  = {2'b01};
            bins wrap  = {2'b10};
        }

        // Size
        cp_size: coverpoint txn.size {
            bins byte_1  = {0};
            bins byte_2  = {1};
            bins byte_4  = {2};
            bins byte_8  = {3};
        }

        // ID
        cp_id: coverpoint txn.id {
            bins id[] = {[0:$]};
        }

        // Cross coverage
        cx_type_burst: cross cp_txn_type, cp_burst;
        cx_type_len:   cross cp_txn_type, cp_len;
        cx_burst_len:  cross cp_burst, cp_len {
            // WRAP burst只能是特定长度
            ignore_bins wrap_invalid = binsof(cp_burst.wrap) && 
                                       !binsof(cp_len) intersect {[0:1], [2:3], [4:7], [8:15]};
        }
        cx_burst_size: cross cp_burst, cp_size;
    endgroup

    // ========================================================================
    // Address Coverage
    // ========================================================================
    covergroup cg_addr;
        option.per_instance = 1;

        // Target slave (based on address)
        cp_slave: coverpoint get_target_slave(txn.addr) {
            bins slave0 = {0};
            bins slave1 = {1};
            bins invalid = {2};  // decode error
        }

        // Address alignment
        cp_align: coverpoint txn.addr[2:0] {
            bins aligned_8   = {0};
            bins aligned_4   = {4};
            bins aligned_2   = {2, 6};
            bins unaligned   = {1, 3, 5, 7};
        }

        // 4KB boundary proximity
        cp_4kb: coverpoint txn.addr[11:0] {
            bins low        = {[0:12'h0FF]};
            bins mid        = {[12'h100:12'hEFF]};
            bins high       = {[12'hF00:12'hFFF]};  // 接近4KB边界
        }
    endgroup

    // ========================================================================
    // Response Coverage
    // ========================================================================
    covergroup cg_resp;
        option.per_instance = 1;

        cp_resp: coverpoint txn.resp {
            bins okay   = {2'b00};
            bins exokay = {2'b01};
            bins slverr = {2'b10};
            bins decerr = {2'b11};
        }

        cx_type_resp: cross cp_resp, txn.txn_type;
    endgroup

    `uvm_component_param_utils(axi_coverage#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))

    // ========================================================================
    // Constructor
    // ========================================================================
    function new(string name, uvm_component parent);
        super.new(name, parent);
        cg_burst = new();
        cg_addr  = new();
        cg_resp  = new();
    endfunction

    // ========================================================================
    // Write (from analysis port)
    // ========================================================================
    function void write(item_t t);
        txn = t;
        cg_burst.sample();
        cg_addr.sample();
        cg_resp.sample();
    endfunction

    // ========================================================================
    // Helper: Get Target Slave
    // ========================================================================
    function int get_target_slave(bit [ADDR_WIDTH-1:0] addr);
        if ((addr & ~32'h3FFF_FFFF) == 32'h0000_0000) return 0;  // S0
        if ((addr & ~32'h3FFF_FFFF) == 32'h4000_0000) return 1;  // S1
        return 2;  // Invalid
    endfunction

    // ========================================================================
    // Report Phase
    // ========================================================================
    function void report_phase(uvm_phase phase);
        super.report_phase(phase);

        `uvm_info("COV", "========== Coverage Summary ==========", UVM_NONE)
        `uvm_info("COV", $sformatf("  Burst Coverage:  %.2f%%", cg_burst.get_coverage()), UVM_NONE)
        `uvm_info("COV", $sformatf("  Address Coverage: %.2f%%", cg_addr.get_coverage()), UVM_NONE)
        `uvm_info("COV", $sformatf("  Response Coverage: %.2f%%", cg_resp.get_coverage()), UVM_NONE)
        `uvm_info("COV", "======================================", UVM_NONE)
    endfunction

endclass
