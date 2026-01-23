// ============================================================================
// axi_master_driver.sv - AXI4 Master Driver
// ============================================================================

class axi_master_driver #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends uvm_driver #(axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH));

    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) item_t;

    // Virtual interface
    virtual axi_if #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) vif;

    // Configuration
    int unsigned resp_timeout = 1000;  // 响应超时周期数

    `uvm_component_param_utils(axi_master_driver#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))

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
        if (!uvm_config_db#(virtual axi_if#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))::get(this, "", "vif", vif)) begin
            `uvm_fatal("NOVIF", "Virtual interface not found")
        end
    endfunction

    // ========================================================================
    // Run Phase
    // ========================================================================
    task run_phase(uvm_phase phase);
        item_t req;

        // 初始化信号
        reset_signals();

        forever begin
            seq_item_port.get_next_item(req);
            `uvm_info("DRV", $sformatf("Got item: %s, ADDR=0x%08h, ID=0x%0h, LEN=%0d",
                      req.txn_type == req.AXI_WRITE ? "WRITE" : "READ",
                      req.addr, req.id, req.len), UVM_MEDIUM)
            drive_transaction(req);
            seq_item_port.item_done();
        end
    endtask

    // ========================================================================
    // Reset Signals
    // ========================================================================
    task reset_signals();
        @(posedge vif.clk);
        vif.mst_drv_cb.awvalid <= 1'b0;
        vif.mst_drv_cb.wvalid  <= 1'b0;
        vif.mst_drv_cb.bready  <= 1'b0;
        vif.mst_drv_cb.arvalid <= 1'b0;
        // Keep rready=1 always - valid AXI4 approach to avoid deadlocks
        // when writes and reads are interleaved
        vif.mst_drv_cb.rready  <= 1'b1;
    endtask

    // ========================================================================
    // Drive Transaction
    // ========================================================================
    task drive_transaction(item_t req);
        if (req.txn_type == item_t::AXI_WRITE) begin
            drive_write(req);
        end else begin
            drive_read(req);
        end
    endtask

    // ========================================================================
    // Drive Write Transaction
    // ========================================================================
    task drive_write(item_t req);
        // 并行执行AW和W通道
        fork
            drive_aw_channel(req);
            drive_w_channel(req);
        join

        // 等待B响应
        wait_b_response(req);
    endtask

    // ========================================================================
    // Drive AW Channel
    // ========================================================================
    task drive_aw_channel(item_t req);
        int wait_cnt = 0;

        `uvm_info("DRV", $sformatf("AW start: ID=0x%0h, ADDR=0x%08h @ %0t", req.id, req.addr, $time), UVM_MEDIUM)

        @(posedge vif.clk);
        vif.mst_drv_cb.awvalid  <= 1'b1;
        vif.mst_drv_cb.awid     <= req.id;
        vif.mst_drv_cb.awaddr   <= req.addr;
        vif.mst_drv_cb.awlen    <= req.len;
        vif.mst_drv_cb.awsize   <= req.size;
        vif.mst_drv_cb.awburst  <= req.burst;
        vif.mst_drv_cb.awlock   <= req.lock;
        vif.mst_drv_cb.awcache  <= req.cache;
        vif.mst_drv_cb.awprot   <= req.prot;
        vif.mst_drv_cb.awqos    <= req.qos;
        vif.mst_drv_cb.awregion <= req.region;

        // 等待握手
        // Bug #17 fix (revised): 使用clocking block的#1step采样awready
        // #1step在Preponed region采样，采样的是posedge之前的稳定值
        // 这避免了在NBA region后采样导致看到更新后的aw_block
        //
        // 时序分析：
        // Cycle N posedge: driver使用NBA驱动awvalid=1
        // Cycle N+1 posedge #1step: 采样awready
        //   - awvalid已经是1（Cycle N NBA后）
        //   - arbiter已经计算出grant（组合逻辑）
        //   - FSM还在WR_IDLE，aw_block=0
        //   - awready=1
        // Cycle N+1 posedge NBA: FSM更新state_q=WR_GRANTED, aw_block变1
        do begin
            @(posedge vif.clk);
            wait_cnt++;
            // Debug: print every cycle for first few cycles
            if (wait_cnt <= 5) begin
                `uvm_info("DRV", $sformatf("AW wait cycle %0d: ID=0x%0h, awready=%b @ %0t",
                          wait_cnt, req.id, vif.mst_drv_cb.awready, $time), UVM_MEDIUM)
            end
            if (wait_cnt % 100 == 0) begin
                `uvm_info("DRV", $sformatf("AW waiting for ready: ID=0x%0h, cnt=%0d, awready=%b @ %0t",
                          req.id, wait_cnt, vif.mst_drv_cb.awready, $time), UVM_MEDIUM)
            end
        // 使用 === 1'b1 明确检查，避免X值被误判为true
        end while (vif.mst_drv_cb.awready !== 1'b1);

        `uvm_info("DRV", $sformatf("AW done: ID=0x%0h @ %0t", req.id, $time), UVM_MEDIUM)
        vif.mst_drv_cb.awvalid <= 1'b0;
    endtask

    // ========================================================================
    // Drive W Channel
    // ========================================================================
    task drive_w_channel(item_t req);
        bit is_last;

        for (int i = 0; i <= req.len; i++) begin
            is_last = (i == req.len);

            // Set wlast BEFORE clock edge for immediate visibility
            vif.wlast = is_last;

            @(posedge vif.clk);
            vif.mst_drv_cb.wvalid <= 1'b1;
            vif.mst_drv_cb.wdata  <= req.wdata[i];
            vif.mst_drv_cb.wstrb  <= req.wstrb[i];

            if (is_last) begin
                `uvm_info("DRV", $sformatf("W beat %0d (LAST): wlast=%b at time %0t",
                          i, vif.wlast, $time), UVM_MEDIUM)
            end

            // 等待握手 - 保持信号稳定直到wready=1
            while (!vif.mst_drv_cb.wready) begin
                // Keep wlast stable
                vif.wlast = is_last;
                @(posedge vif.clk);
                // 重新驱动所有W通道信号
                vif.mst_drv_cb.wvalid <= 1'b1;
                vif.mst_drv_cb.wdata  <= req.wdata[i];
                vif.mst_drv_cb.wstrb  <= req.wstrb[i];
            end
        end

        // Deassert wvalid and wlast immediately after last handshake
        // Use direct assignment to avoid NBA delay - this takes effect immediately
        // so the next posedge will see wvalid=0
        vif.wvalid = 1'b0;
        vif.wlast = 1'b0;
    endtask

    // ========================================================================
    // Wait B Response
    // ========================================================================
    task wait_b_response(item_t req);
        int timeout_cnt = 0;

        vif.mst_drv_cb.bready <= 1'b1;

        do begin
            @(posedge vif.clk);
            timeout_cnt++;
            if (timeout_cnt > resp_timeout) begin
                `uvm_error("TIMEOUT", $sformatf("B response timeout for ID=0x%0h", req.id))
                break;
            end
        end while (!vif.mst_drv_cb.bvalid);

        if (vif.mst_drv_cb.bvalid) begin
            req.resp = vif.mst_drv_cb.bresp;
            `uvm_info("DRV", $sformatf("Write complete: ID=0x%0h, RESP=%s",
                      vif.mst_drv_cb.bid, req.get_resp_str()), UVM_MEDIUM)
        end

        @(posedge vif.clk);
        vif.mst_drv_cb.bready <= 1'b0;
    endtask

    // ========================================================================
    // Drive Read Transaction
    // ========================================================================
    task drive_read(item_t req);
        // 发送AR
        drive_ar_channel(req);

        // 等待R响应
        wait_r_response(req);
    endtask

    // ========================================================================
    // Drive AR Channel
    // ========================================================================
    task drive_ar_channel(item_t req);
        @(posedge vif.clk);
        vif.mst_drv_cb.arvalid  <= 1'b1;
        vif.mst_drv_cb.arid     <= req.id;
        vif.mst_drv_cb.araddr   <= req.addr;
        vif.mst_drv_cb.arlen    <= req.len;
        vif.mst_drv_cb.arsize   <= req.size;
        vif.mst_drv_cb.arburst  <= req.burst;
        vif.mst_drv_cb.arlock   <= req.lock;
        vif.mst_drv_cb.arcache  <= req.cache;
        vif.mst_drv_cb.arprot   <= req.prot;
        vif.mst_drv_cb.arqos    <= req.qos;
        vif.mst_drv_cb.arregion <= req.region;

        // 等待握手 - 使用 === 1'b1 明确检查，避免X值被误判
        do begin
            @(posedge vif.clk);
        end while (vif.mst_drv_cb.arready !== 1'b1);

        vif.mst_drv_cb.arvalid <= 1'b0;
    endtask

    // ========================================================================
    // Wait R Response
    // ========================================================================
    task wait_r_response(item_t req);
        int beat_cnt = 0;
        int timeout_cnt = 0;

        // rready is already 1 from reset_signals (kept high always)

        while (beat_cnt <= req.len) begin
            @(posedge vif.clk);
            timeout_cnt++;

            if (timeout_cnt > resp_timeout) begin
                `uvm_error("TIMEOUT", $sformatf("R response timeout for ID=0x%0h, beat=%0d",
                          req.id, beat_cnt))
                break;
            end

            if (vif.mst_drv_cb.rvalid) begin
                req.rdata[beat_cnt] = vif.mst_drv_cb.rdata;
                req.resp = vif.mst_drv_cb.rresp;

                `uvm_info("DRV", $sformatf("Read beat %0d: ID=0x%0h, DATA=0x%016h, LAST=%0b",
                          beat_cnt, vif.mst_drv_cb.rid, vif.mst_drv_cb.rdata, vif.mst_drv_cb.rlast),
                          UVM_HIGH)

                if (vif.mst_drv_cb.rlast) begin
                    beat_cnt = req.len + 1;  // 退出循环
                end else begin
                    beat_cnt++;
                end
                timeout_cnt = 0;
            end
        end

        // Keep rready=1 (don't deassert) to allow accepting R responses
        // even during subsequent write transactions
    endtask

endclass
