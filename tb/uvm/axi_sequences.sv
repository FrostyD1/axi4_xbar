// ============================================================================
// axi_sequences.sv - AXI4 Test Sequences
// ============================================================================

// ============================================================================
// Base Sequence
// ============================================================================
class axi_base_seq #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends uvm_sequence #(axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH));

    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) item_t;

    `uvm_object_param_utils(axi_base_seq#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))

    function new(string name = "axi_base_seq");
        super.new(name);
    endfunction

    // Helper: Create write transaction
    task do_write(
        bit [ADDR_WIDTH-1:0] addr,
        bit [ID_WIDTH-1:0]   id = 0,
        int unsigned         len = 0,
        bit [2:0]            size = 3,
        bit [1:0]            burst = 2'b01
    );
        item_t req;
        req = item_t::type_id::create("write_req");
        
        start_item(req);
        assert(req.randomize() with {
            txn_type == item_t::AXI_WRITE;
            req.addr == addr;
            req.id == id;
            req.len == len;
            req.size == size;
            req.burst == burst;
        });
        finish_item(req);
    endtask

    // Helper: Create read transaction
    task do_read(
        bit [ADDR_WIDTH-1:0] addr,
        bit [ID_WIDTH-1:0]   id = 0,
        int unsigned         len = 0,
        bit [2:0]            size = 3,
        bit [1:0]            burst = 2'b01
    );
        item_t req;
        req = item_t::type_id::create("read_req");
        
        start_item(req);
        assert(req.randomize() with {
            txn_type == item_t::AXI_READ;
            req.addr == addr;
            req.id == id;
            req.len == len;
            req.size == size;
            req.burst == burst;
        });
        finish_item(req);
    endtask

endclass

// ============================================================================
// Single Write Sequence
// ============================================================================
class axi_single_write_seq #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends axi_base_seq #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH);

    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) item_t;

    rand bit [ADDR_WIDTH-1:0] addr;
    rand bit [ID_WIDTH-1:0]   id;
    rand bit [DATA_WIDTH-1:0] data;

    `uvm_object_param_utils(axi_single_write_seq#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))

    function new(string name = "axi_single_write_seq");
        super.new(name);
    endfunction

    task body();
        item_t req;
        req = item_t::type_id::create("write_req");
        
        start_item(req);
        assert(req.randomize() with {
            txn_type == item_t::AXI_WRITE;
            req.addr == local::addr;
            req.id == local::id;
            req.len == 0;
            req.size == $clog2(STRB_WIDTH);
            req.burst == 2'b01;
        });
        req.wdata[0] = data;
        req.wstrb[0] = {STRB_WIDTH{1'b1}};
        finish_item(req);
    endtask

endclass

// ============================================================================
// Single Read Sequence
// ============================================================================
class axi_single_read_seq #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends axi_base_seq #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH);

    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) item_t;

    rand bit [ADDR_WIDTH-1:0] addr;
    rand bit [ID_WIDTH-1:0]   id;

    `uvm_object_param_utils(axi_single_read_seq#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))

    function new(string name = "axi_single_read_seq");
        super.new(name);
    endfunction

    task body();
        item_t req;
        req = item_t::type_id::create("read_req");
        
        start_item(req);
        assert(req.randomize() with {
            txn_type == item_t::AXI_READ;
            req.addr == local::addr;
            req.id == local::id;
            req.len == 0;
            req.size == $clog2(STRB_WIDTH);
            req.burst == 2'b01;
        });
        finish_item(req);
    endtask

endclass

// ============================================================================
// Burst Write Sequence
// ============================================================================
class axi_burst_write_seq #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends axi_base_seq #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH);

    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) item_t;

    rand bit [ADDR_WIDTH-1:0] addr;
    rand bit [ID_WIDTH-1:0]   id;
    rand bit [7:0]            len;
    rand bit [1:0]            burst;

    constraint c_len { len inside {[0:15]}; }
    constraint c_burst { burst inside {2'b00, 2'b01, 2'b10}; }
    constraint c_wrap_len { (burst == 2'b10) -> len inside {1, 3, 7, 15}; }

    `uvm_object_param_utils(axi_burst_write_seq#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))

    function new(string name = "axi_burst_write_seq");
        super.new(name);
    endfunction

    task body();
        item_t req;
        req = item_t::type_id::create("burst_write_req");
        
        start_item(req);
        assert(req.randomize() with {
            txn_type == item_t::AXI_WRITE;
            req.addr == local::addr;
            req.id == local::id;
            req.len == local::len;
            req.size == $clog2(STRB_WIDTH);
            req.burst == local::burst;
        });
        finish_item(req);
        
        `uvm_info("SEQ", $sformatf("Burst Write: ADDR=0x%08h, LEN=%0d, BURST=%s",
                  addr, len, req.get_burst_str()), UVM_MEDIUM)
    endtask

endclass

// ============================================================================
// Burst Read Sequence
// ============================================================================
class axi_burst_read_seq #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends axi_base_seq #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH);

    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) item_t;

    rand bit [ADDR_WIDTH-1:0] addr;
    rand bit [ID_WIDTH-1:0]   id;
    rand bit [7:0]            len;
    rand bit [1:0]            burst;

    constraint c_len { len inside {[0:15]}; }
    constraint c_burst { burst inside {2'b00, 2'b01, 2'b10}; }
    constraint c_wrap_len { (burst == 2'b10) -> len inside {1, 3, 7, 15}; }

    `uvm_object_param_utils(axi_burst_read_seq#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))

    function new(string name = "axi_burst_read_seq");
        super.new(name);
    endfunction

    task body();
        item_t req;
        req = item_t::type_id::create("burst_read_req");
        
        start_item(req);
        assert(req.randomize() with {
            txn_type == item_t::AXI_READ;
            req.addr == local::addr;
            req.id == local::id;
            req.len == local::len;
            req.size == $clog2(STRB_WIDTH);
            req.burst == local::burst;
        });
        finish_item(req);
        
        `uvm_info("SEQ", $sformatf("Burst Read: ADDR=0x%08h, LEN=%0d, BURST=%s",
                  addr, len, req.get_burst_str()), UVM_MEDIUM)
    endtask

endclass

// ============================================================================
// Write-Read-Back Sequence
// ============================================================================
class axi_write_read_seq #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends axi_base_seq #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH);

    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) item_t;

    rand bit [ADDR_WIDTH-1:0] addr;
    rand bit [ID_WIDTH-1:0]   id;
    rand bit [7:0]            len;

    constraint c_len { len inside {[0:7]}; }

    `uvm_object_param_utils(axi_write_read_seq#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))

    function new(string name = "axi_write_read_seq");
        super.new(name);
    endfunction

    task body();
        item_t wr_req, rd_req;
        
        // Write
        wr_req = item_t::type_id::create("wr_req");
        start_item(wr_req);
        assert(wr_req.randomize() with {
            txn_type == item_t::AXI_WRITE;
            wr_req.addr == local::addr;
            wr_req.id == local::id;
            wr_req.len == local::len;
            wr_req.burst == 2'b01;  // INCR
        });
        finish_item(wr_req);
        
        // Read back
        rd_req = item_t::type_id::create("rd_req");
        start_item(rd_req);
        assert(rd_req.randomize() with {
            txn_type == item_t::AXI_READ;
            rd_req.addr == local::addr;
            rd_req.id == local::id;
            rd_req.len == local::len;
            rd_req.burst == 2'b01;
        });
        finish_item(rd_req);
    endtask

endclass

// ============================================================================
// Random Traffic Sequence
// ============================================================================
class axi_random_seq #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends axi_base_seq #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH);

    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) item_t;

    rand int unsigned num_txns;
    
    // Address ranges
    bit [ADDR_WIDTH-1:0] addr_lo = 32'h0000_0000;
    bit [ADDR_WIDTH-1:0] addr_hi = 32'h7FFF_FFFF;

    constraint c_num { num_txns inside {[10:100]}; }

    `uvm_object_param_utils(axi_random_seq#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))

    function new(string name = "axi_random_seq");
        super.new(name);
    endfunction

    task body();
        item_t req;
        
        `uvm_info("SEQ", $sformatf("Starting random sequence with %0d transactions", num_txns), UVM_MEDIUM)
        
        for (int i = 0; i < num_txns; i++) begin
            req = item_t::type_id::create($sformatf("req_%0d", i));
            
            start_item(req);
            assert(req.randomize() with {
                req.addr >= local::addr_lo;
                req.addr <= local::addr_hi;
                req.len <= 15;
            });
            finish_item(req);
        end
    endtask

endclass

// ============================================================================
// Concurrent Write Sequence (for contention testing)
// ============================================================================
class axi_concurrent_write_seq #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends axi_base_seq #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH);

    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) item_t;

    // Target same slave
    rand bit [ADDR_WIDTH-1:0] base_addr;
    rand int unsigned num_writes;
    
    constraint c_s0_addr { base_addr inside {[32'h0000_0000:32'h3FFF_FF00]}; }
    constraint c_num { num_writes inside {[5:20]}; }

    `uvm_object_param_utils(axi_concurrent_write_seq#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))

    function new(string name = "axi_concurrent_write_seq");
        super.new(name);
    endfunction

    task body();
        item_t req;
        
        for (int i = 0; i < num_writes; i++) begin
            req = item_t::type_id::create($sformatf("wr_%0d", i));
            
            start_item(req);
            assert(req.randomize() with {
                txn_type == item_t::AXI_WRITE;
                req.addr == local::base_addr + i * 64;  // 不重叠
                req.len inside {[0:7]};
                req.burst == 2'b01;
            });
            finish_item(req);
        end
    endtask

endclass

// ============================================================================
// Decode Error Sequence
// ============================================================================
class axi_decerr_seq #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends axi_base_seq #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH);

    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) item_t;

    `uvm_object_param_utils(axi_decerr_seq#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))

    function new(string name = "axi_decerr_seq");
        super.new(name);
    endfunction

    task body();
        item_t req;
        
        // Write to invalid address
        req = item_t::type_id::create("invalid_wr");
        start_item(req);
        assert(req.randomize() with {
            txn_type == item_t::AXI_WRITE;
            req.addr >= 32'h8000_0000;  // 无效地址区域
            req.len == 0;
        });
        finish_item(req);
        
        // Read from invalid address
        req = item_t::type_id::create("invalid_rd");
        start_item(req);
        assert(req.randomize() with {
            txn_type == item_t::AXI_READ;
            req.addr >= 32'h8000_0000;
            req.len == 0;
        });
        finish_item(req);
    endtask

endclass
