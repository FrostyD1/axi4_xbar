// ============================================================================
// axi_scoreboard.sv - AXI4 Scoreboard
// ============================================================================

// Analysis Imp declarations - must be before class definition
// Note: These are declared in axi_uvm_pkg.sv to avoid duplication

class axi_scoreboard #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends uvm_scoreboard;

    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) item_t;

    // Analysis exports for Master side
    uvm_analysis_imp_m0_w #(item_t, axi_scoreboard#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH)) m0_w_imp;
    uvm_analysis_imp_m0_r #(item_t, axi_scoreboard#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH)) m0_r_imp;
    uvm_analysis_imp_m1_w #(item_t, axi_scoreboard#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH)) m1_w_imp;
    uvm_analysis_imp_m1_r #(item_t, axi_scoreboard#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH)) m1_r_imp;

    // Reference memory model
    bit [7:0] ref_memory [bit [ADDR_WIDTH-1:0]];

    // Statistics
    int unsigned m0_wr_cnt = 0;
    int unsigned m0_rd_cnt = 0;
    int unsigned m1_wr_cnt = 0;
    int unsigned m1_rd_cnt = 0;
    int unsigned err_cnt   = 0;
    int unsigned pass_cnt  = 0;

    `uvm_component_param_utils(axi_scoreboard#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))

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

        m0_w_imp = new("m0_w_imp", this);
        m0_r_imp = new("m0_r_imp", this);
        m1_w_imp = new("m1_w_imp", this);
        m1_r_imp = new("m1_r_imp", this);
    endfunction

    // ========================================================================
    // Write Callbacks
    // ========================================================================

    // M0 Write
    function void write_m0_w(item_t txn);
        m0_wr_cnt++;
        process_write(txn, "M0");
    endfunction

    // M0 Read
    function void write_m0_r(item_t txn);
        m0_rd_cnt++;
        process_read(txn, "M0");
    endfunction

    // M1 Write
    function void write_m1_w(item_t txn);
        m1_wr_cnt++;
        process_write(txn, "M1");
    endfunction

    // M1 Read
    function void write_m1_r(item_t txn);
        m1_rd_cnt++;
        process_read(txn, "M1");
    endfunction

    // ========================================================================
    // Process Write
    // ========================================================================
    function void process_write(item_t txn, string master);
        bit [ADDR_WIDTH-1:0] beat_addr;

        `uvm_info("SCB", $sformatf("[%s] Write: ADDR=0x%08h, LEN=%0d, RESP=%s",
                  master, txn.addr, txn.len, txn.get_resp_str()), UVM_MEDIUM)

        // 检查响应
        if (txn.resp != 2'b00) begin
            if (txn.addr >= 32'h8000_0000) begin
                // 预期DECERR
                `uvm_info("SCB", $sformatf("[%s] Expected DECERR for invalid address", master), UVM_MEDIUM)
                pass_cnt++;
            end else begin
                `uvm_error("SCB", $sformatf("[%s] Unexpected error response: %s", master, txn.get_resp_str()))
                err_cnt++;
            end
            return;
        end

        // 更新参考内存
        for (int beat = 0; beat <= txn.len; beat++) begin
            beat_addr = calc_beat_addr(txn.addr, txn.size, txn.burst, beat);

            for (int i = 0; i < STRB_WIDTH; i++) begin
                if (txn.wstrb[beat][i]) begin
                    ref_memory[beat_addr + i] = txn.wdata[beat][i*8 +: 8];
                end
            end
        end

        pass_cnt++;
    endfunction

    // ========================================================================
    // Process Read
    // ========================================================================
    function void process_read(item_t txn, string master);
        bit [ADDR_WIDTH-1:0] beat_addr;
        bit [DATA_WIDTH-1:0] expected_data;
        bit mismatch = 0;

        `uvm_info("SCB", $sformatf("[%s] Read: ADDR=0x%08h, LEN=%0d, RESP=%s",
                  master, txn.addr, txn.len, txn.get_resp_str()), UVM_MEDIUM)

        // 检查响应
        if (txn.resp != 2'b00) begin
            if (txn.addr >= 32'h8000_0000) begin
                `uvm_info("SCB", $sformatf("[%s] Expected DECERR for invalid address", master), UVM_MEDIUM)
                pass_cnt++;
            end else begin
                `uvm_error("SCB", $sformatf("[%s] Unexpected error response: %s", master, txn.get_resp_str()))
                err_cnt++;
            end
            return;
        end

        // 比较数据
        for (int beat = 0; beat <= txn.len; beat++) begin
            beat_addr = calc_beat_addr(txn.addr, txn.size, txn.burst, beat);

            // 从参考内存读取期望值
            expected_data = '0;
            for (int i = 0; i < STRB_WIDTH; i++) begin
                if (ref_memory.exists(beat_addr + i)) begin
                    expected_data[i*8 +: 8] = ref_memory[beat_addr + i];
                end
            end

            // 比较 (只比较有效字节)
            if (txn.rdata[beat] !== expected_data) begin
                `uvm_error("SCB", $sformatf("[%s] Data mismatch at beat %0d, ADDR=0x%08h: Expected=0x%016h, Got=0x%016h",
                          master, beat, beat_addr, expected_data, txn.rdata[beat]))
                mismatch = 1;
            end
        end

        if (mismatch) begin
            err_cnt++;
        end else begin
            pass_cnt++;
        end
    endfunction

    // ========================================================================
    // Calculate Beat Address
    // ========================================================================
    function bit [ADDR_WIDTH-1:0] calc_beat_addr(
        bit [ADDR_WIDTH-1:0] start_addr,
        bit [2:0]            size,
        bit [1:0]            burst,
        int                  beat_num
    );
        bit [ADDR_WIDTH-1:0] aligned_addr;
        int unsigned         incr;

        aligned_addr = start_addr & ~((1 << size) - 1);
        incr = 1 << size;

        case (burst)
            2'b00:   return aligned_addr;  // FIXED
            2'b01:   return aligned_addr + beat_num * incr;  // INCR
            2'b10:   return aligned_addr + beat_num * incr;  // WRAP (简化)
            default: return aligned_addr;
        endcase
    endfunction

    // ========================================================================
    // Initialize Reference Memory
    // ========================================================================
    function void init_ref_memory(bit [ADDR_WIDTH-1:0] start_addr, int unsigned size, bit [7:0] init_val = 8'h00);
        for (int i = 0; i < size; i++) begin
            ref_memory[start_addr + i] = init_val;
        end
    endfunction

    // ========================================================================
    // Report Phase
    // ========================================================================
    function void report_phase(uvm_phase phase);
        super.report_phase(phase);

        `uvm_info("SCB", "========== Scoreboard Summary ==========", UVM_NONE)
        `uvm_info("SCB", $sformatf("  M0 Writes: %0d", m0_wr_cnt), UVM_NONE)
        `uvm_info("SCB", $sformatf("  M0 Reads:  %0d", m0_rd_cnt), UVM_NONE)
        `uvm_info("SCB", $sformatf("  M1 Writes: %0d", m1_wr_cnt), UVM_NONE)
        `uvm_info("SCB", $sformatf("  M1 Reads:  %0d", m1_rd_cnt), UVM_NONE)
        `uvm_info("SCB", $sformatf("  PASS:      %0d", pass_cnt), UVM_NONE)
        `uvm_info("SCB", $sformatf("  ERRORS:    %0d", err_cnt), UVM_NONE)
        `uvm_info("SCB", "=========================================", UVM_NONE)

        if (err_cnt > 0) begin
            `uvm_error("SCB", "TEST FAILED - Errors detected!")
        end else begin
            `uvm_info("SCB", "TEST PASSED", UVM_NONE)
        end
    endfunction

endclass
