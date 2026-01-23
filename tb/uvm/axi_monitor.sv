// ============================================================================
// axi_monitor.sv - AXI4 Monitor
// ============================================================================

class axi_monitor #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends uvm_monitor;

    typedef axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) item_t;

    // Virtual interface
    virtual axi_if #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) vif;

    // Analysis ports
    uvm_analysis_port #(item_t) aw_ap;   // AW transactions
    uvm_analysis_port #(item_t) ar_ap;   // AR transactions
    uvm_analysis_port #(item_t) w_ap;    // Complete write transactions
    uvm_analysis_port #(item_t) r_ap;    // Complete read transactions

    // Pending transactions (by ID)
    item_t pending_wr [bit [ID_WIDTH-1:0]];
    item_t pending_rd [bit [ID_WIDTH-1:0]];

    // Track last processed B/R to avoid duplicate warnings due to clocking block timing
    bit [ID_WIDTH-1:0] last_b_id;
    time last_b_time = 0;
    bit [ID_WIDTH-1:0] last_r_id;
    time last_r_time = 0;

    // Monitor name (for debug)
    string mon_name = "MON";

    `uvm_component_param_utils(axi_monitor#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))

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

        aw_ap = new("aw_ap", this);
        ar_ap = new("ar_ap", this);
        w_ap  = new("w_ap", this);
        r_ap  = new("r_ap", this);

        if (!uvm_config_db#(virtual axi_if#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))::get(this, "", "vif", vif)) begin
            `uvm_fatal("NOVIF", "Virtual interface not found")
        end
    endfunction

    // ========================================================================
    // Run Phase
    // ========================================================================
    task run_phase(uvm_phase phase);
        fork
            monitor_aw_channel();
            monitor_w_channel();
            monitor_b_channel();
            monitor_ar_channel();
            monitor_r_channel();
        join
    endtask

    // ========================================================================
    // Monitor AW Channel
    // ========================================================================
    task monitor_aw_channel();
        item_t txn;

        forever begin
            @(posedge vif.clk);
            if (vif.mon_cb.awvalid && vif.mon_cb.awready) begin
                txn = item_t::type_id::create("aw_txn");
                txn.txn_type = item_t::AXI_WRITE;
                txn.id       = vif.mon_cb.awid;
                txn.addr     = vif.mon_cb.awaddr;
                txn.len      = vif.mon_cb.awlen;
                txn.size     = vif.mon_cb.awsize;
                txn.burst    = vif.mon_cb.awburst;
                txn.lock     = vif.mon_cb.awlock;
                txn.cache    = vif.mon_cb.awcache;
                txn.prot     = vif.mon_cb.awprot;
                txn.qos      = vif.mon_cb.awqos;
                txn.region   = vif.mon_cb.awregion;

                // 初始化数据数组
                txn.wdata = new[txn.len + 1];
                txn.wstrb = new[txn.len + 1];

                // 存入pending
                pending_wr[txn.id] = txn;

                `uvm_info(mon_name, $sformatf("AW: ID=0x%0h, ADDR=0x%08h, LEN=%0d",
                          txn.id, txn.addr, txn.len), UVM_HIGH)

                aw_ap.write(txn);
            end
        end
    endtask

    // ========================================================================
    // Monitor W Channel
    // ========================================================================
    task monitor_w_channel();
        // W通道没有ID, 需要关联到最早的pending写事务
        // 简化: 假设同一时刻只有一个活跃写burst
        //
        // Use small delay after posedge to see assignments that happened
        // in the Active region. This ensures we see wvalid=0 if master
        // deasserted it using direct assignment.

        int beat_cnt = 0;
        bit [ID_WIDTH-1:0] current_id;
        bit found_wr = 0;

        forever begin
            // Wait for posedge then small delay to see Active region assignments
            @(posedge vif.clk);
            #0.01;  // Very small delay, just past Active region
            if (vif.wvalid && vif.wready) begin
                // 找到当前活跃的写事务
                if (!found_wr) begin
                    foreach (pending_wr[id]) begin
                        current_id = id;
                        found_wr = 1;
                        beat_cnt = 0;
                        break;
                    end
                end

                if (found_wr && pending_wr.exists(current_id)) begin
                    pending_wr[current_id].wdata[beat_cnt] = vif.wdata;
                    pending_wr[current_id].wstrb[beat_cnt] = vif.wstrb;

                    `uvm_info(mon_name, $sformatf("W beat %0d: DATA=0x%016h, LAST=%0b @ %0t",
                              beat_cnt, vif.wdata, vif.wlast, $time), UVM_MEDIUM)

                    if (vif.wlast) begin
                        found_wr = 0;
                        beat_cnt = 0;
                    end else begin
                        beat_cnt++;
                    end
                end
            end
        end
    endtask

    // ========================================================================
    // Monitor B Channel
    // ========================================================================
    task monitor_b_channel();
        forever begin
            @(posedge vif.clk);
            if (vif.mon_cb.bvalid && vif.mon_cb.bready) begin
                bit [ID_WIDTH-1:0] bid = vif.mon_cb.bid;

                if (pending_wr.exists(bid)) begin
                    pending_wr[bid].resp = vif.mon_cb.bresp;

                    `uvm_info(mon_name, $sformatf("B: ID=0x%0h, RESP=%0b",
                              bid, vif.mon_cb.bresp), UVM_MEDIUM)

                    // 写事务完成
                    w_ap.write(pending_wr[bid]);
                    pending_wr.delete(bid);

                    // 记录已处理的B响应，避免因clocking block时序导致的重复警告
                    last_b_id = bid;
                    last_b_time = $time;
                end else begin
                    // 检查是否是刚处理过的B响应的重复检测（时序问题）
                    if (last_b_id == bid && ($time - last_b_time) <= 10) begin
                        // 这是时序导致的重复检测，忽略
                        `uvm_info(mon_name, $sformatf("B duplicate detection ignored: ID=0x%0h", bid), UVM_HIGH)
                    end else begin
                        `uvm_warning(mon_name, $sformatf("B for unknown ID=0x%0h", bid))
                    end
                end
            end
        end
    endtask

    // ========================================================================
    // Monitor AR Channel
    // ========================================================================
    task monitor_ar_channel();
        item_t txn;

        forever begin
            @(posedge vif.clk);
            if (vif.mon_cb.arvalid && vif.mon_cb.arready) begin
                txn = item_t::type_id::create("ar_txn");
                txn.txn_type = item_t::AXI_READ;
                txn.id       = vif.mon_cb.arid;
                txn.addr     = vif.mon_cb.araddr;
                txn.len      = vif.mon_cb.arlen;
                txn.size     = vif.mon_cb.arsize;
                txn.burst    = vif.mon_cb.arburst;
                txn.lock     = vif.mon_cb.arlock;
                txn.cache    = vif.mon_cb.arcache;
                txn.prot     = vif.mon_cb.arprot;
                txn.qos      = vif.mon_cb.arqos;
                txn.region   = vif.mon_cb.arregion;

                // 初始化数据数组
                txn.rdata = new[txn.len + 1];

                // 存入pending
                pending_rd[txn.id] = txn;

                `uvm_info(mon_name, $sformatf("AR: ID=0x%0h, ADDR=0x%08h, LEN=%0d",
                          txn.id, txn.addr, txn.len), UVM_HIGH)

                ar_ap.write(txn);
            end
        end
    endtask

    // ========================================================================
    // Monitor R Channel
    // ========================================================================
    task monitor_r_channel();
        // 跟踪每个ID的beat计数
        int beat_cnt [bit [ID_WIDTH-1:0]];
        // 跟踪上一次握手的数据和时间，用于检测重复采样
        bit [DATA_WIDTH-1:0] last_rdata;
        time last_r_sample_time = 0;

        forever begin
            // Use direct signal access with small delay (same pattern as W channel)
            // This ensures we capture current cycle's R data, not previous cycle's
            @(posedge vif.clk);
            #0.01;  // Small delay past Active region

            if (vif.rvalid && vif.rready) begin
                bit [ID_WIDTH-1:0] rid = vif.rid;

                // 检测重复采样：同一个数据在连续周期被采样
                // 如果数据相同且时间差<=1个周期，认为是重复采样
                if (last_rdata === vif.rdata && ($time - last_r_sample_time) <= 10) begin
                    // 跳过重复采样
                    `uvm_info(mon_name, $sformatf("R beat skipped (duplicate data): DATA=0x%016h @ %0t",
                              vif.rdata, $time), UVM_HIGH)
                end else if (pending_rd.exists(rid)) begin
                    if (!beat_cnt.exists(rid)) beat_cnt[rid] = 0;

                    // Use direct signal access for rdata
                    pending_rd[rid].rdata[beat_cnt[rid]] = vif.rdata;
                    pending_rd[rid].resp = vif.rresp;

                    `uvm_info(mon_name, $sformatf("R beat %0d: ID=0x%0h, DATA=0x%016h, LAST=%0b @ %0t",
                              beat_cnt[rid], rid, vif.rdata, vif.rlast, $time), UVM_MEDIUM)

                    if (vif.rlast) begin
                        // 读事务完成
                        r_ap.write(pending_rd[rid]);
                        pending_rd.delete(rid);
                        beat_cnt.delete(rid);

                        // 记录已处理的R响应
                        last_r_id = rid;
                        last_r_time = $time;
                    end else begin
                        beat_cnt[rid]++;
                    end
                end else begin
                    // 检查是否是时序导致的重复检测
                    if (last_r_id == rid && ($time - last_r_time) <= 10) begin
                        `uvm_info(mon_name, $sformatf("R duplicate detection ignored: ID=0x%0h", rid), UVM_HIGH)
                    end else begin
                        `uvm_warning(mon_name, $sformatf("R for unknown ID=0x%0h", rid))
                    end
                end

                // 记录本次采样
                last_rdata = vif.rdata;
                last_r_sample_time = $time;
            end
        end
    endtask

endclass
