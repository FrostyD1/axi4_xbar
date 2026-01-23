// ============================================================================
// axi_slave_driver.sv - AXI4 Slave Driver (Memory Model)
// ============================================================================

class axi_slave_driver #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 5,    // Slave侧ID宽度
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends uvm_driver;

    // Virtual interface
    virtual axi_if #(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH) vif;

    // Memory model (关联数组)
    bit [7:0] memory [bit [ADDR_WIDTH-1:0]];

    // 配置
    int unsigned aw_delay_min = 0;
    int unsigned aw_delay_max = 2;
    int unsigned w_delay_min  = 0;
    int unsigned w_delay_max  = 2;
    int unsigned ar_delay_min = 0;
    int unsigned ar_delay_max = 2;
    int unsigned r_delay_min  = 0;
    int unsigned r_delay_max  = 3;
    int unsigned b_delay_min  = 0;
    int unsigned b_delay_max  = 2;

    // 随机backpressure开关
    bit enable_random_backpressure = 1;

    // 写事务队列
    typedef struct {
        bit [ID_WIDTH-1:0]    id;
        bit [ADDR_WIDTH-1:0]  addr;
        bit [7:0]             len;
        bit [2:0]             size;
        bit [1:0]             burst;
        int                   beat_cnt;
        bit                   wlast_seen;  // Flag to track if wlast was received
    } wr_txn_t;

    wr_txn_t wr_queue[$];

    `uvm_component_param_utils(axi_slave_driver#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))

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
        // 初始化信号
        reset_signals();

        fork
            handle_aw_channel();
            handle_w_channel();
            handle_b_channel();
            handle_ar_channel();
        join
    endtask

    // ========================================================================
    // Reset Signals
    // ========================================================================
    task reset_signals();
        @(posedge vif.clk);
        // Use direct assignment for signals not in clocking block
        vif.awready = 1'b0;
        vif.wready  = 1'b0;
        vif.slv_drv_cb.bvalid  <= 1'b0;  // B channel still uses clocking block
        vif.arready = 1'b0;
        vif.rvalid  = 1'b0;
    endtask

    // ========================================================================
    // Handle AW Channel
    // ========================================================================
    task handle_aw_channel();
        wr_txn_t txn;

        forever begin
            // 随机延迟
            if (enable_random_backpressure) begin
                repeat ($urandom_range(aw_delay_min, aw_delay_max)) @(posedge vif.clk);
            end

            // Use direct assignment for immediate RTL visibility (same fix as wready)
            vif.awready = 1'b1;

            @(posedge vif.clk);
            while (!vif.slv_drv_cb.awvalid) begin
                vif.awready = 1'b1;  // Keep awready asserted
                @(posedge vif.clk);
            end

            // 捕获AW信息
            txn.id         = vif.slv_drv_cb.awid;
            txn.addr       = vif.slv_drv_cb.awaddr;
            txn.len        = vif.slv_drv_cb.awlen;
            txn.size       = vif.slv_drv_cb.awsize;
            txn.burst      = vif.slv_drv_cb.awburst;
            txn.beat_cnt   = 0;
            txn.wlast_seen = 0;  // Initialize wlast tracking

            wr_queue.push_back(txn);

            `uvm_info("SLV_DRV", $sformatf("AW received: ID=0x%0h, ADDR=0x%08h, LEN=%0d",
                      txn.id, txn.addr, txn.len), UVM_MEDIUM)

            // 等待一个时钟周期再撤销awready
            // 这给master driver足够的时间采样awready=1（使用#1延迟采样）
            @(posedge vif.clk);
            vif.awready = 1'b0;  // 在下一个posedge后撤销

            // Bug fix: 等待awvalid变成0，避免重复处理同一个AW请求
            // Master在收到awready=1后会撤销awvalid (NBA)
            // 使用直接信号访问并添加延迟确保看到更新后的值
            #1;
            while (vif.awvalid) begin
                @(posedge vif.clk);
                #1;
            end
        end
    endtask

    // ========================================================================
    // Handle W Channel
    // ========================================================================
    // 重新设计的W channel处理器，使用简单的状态机确保RTL能看到完整的handshake
    task handle_w_channel();
        forever begin
            int txn_idx;
            bit got_beat;

            // 步骤1: 等待有可处理的事务
            wait(wr_queue.size() > 0);

            // 步骤2: 找到当前应该处理的事务索引
            // 如果queue[0]已完成(wlast_seen=1)但B还没pop，检查queue[1]
            txn_idx = 0;
            if (wr_queue[0].wlast_seen && wr_queue.size() > 1) begin
                txn_idx = 1;
            end

            // 如果当前事务已完成，等待B channel pop或新事务到来
            if (wr_queue[txn_idx].wlast_seen) begin
                @(posedge vif.clk);
                continue;
            end

            // 步骤3: 可选的随机backpressure延迟
            // IMPORTANT: Set wready=1 at negedge (mid-cycle) so it's stable
            // for the next posedge. This ensures master's #1step and monitor's
            // #0.01 both see the same wready value.
            if (enable_random_backpressure) begin
                int delay = $urandom_range(w_delay_min, w_delay_max);
                repeat (delay) @(posedge vif.clk);
            end

            // 步骤4: 再次验证事务仍然有效
            if (wr_queue.size() == 0) continue;
            txn_idx = 0;
            if (wr_queue[0].wlast_seen && wr_queue.size() > 1) txn_idx = 1;
            if (wr_queue[txn_idx].wlast_seen) continue;

            // 步骤5: 处理W beat
            // Set wready=1 at negedge to ensure it's stable for next posedge
            // This way master's #1step sampling sees the same value as monitor
            @(negedge vif.clk);
            vif.wready = 1'b1;

            // Wait for posedge, then small delay to let NBA complete
            @(posedge vif.clk);
            #0.1;  // Small delay after posedge to let NBA updates take effect

            // 检查wvalid using direct signal access (not clocking block)
            got_beat = vif.wvalid;

            // 如果wvalid=0，继续等待，保持wready=1
            while (!got_beat) begin
                @(posedge vif.clk);
                #0.1;
                got_beat = vif.wvalid;
            end

            // 步骤6: wvalid && wready handshake detected
            // After #0.1, master's NBA outputs have taken effect.
            // Capture the W data using direct signal access.

            // 再次验证队列
            if (wr_queue.size() == 0) begin
                `uvm_info("SLV_DRV", "W beat received but wr_queue is empty - skipping", UVM_MEDIUM)
                vif.wready = 1'b0;
                continue;
            end

            txn_idx = 0;
            if (wr_queue[0].wlast_seen && wr_queue.size() > 1) txn_idx = 1;

            begin
                wr_txn_t txn = wr_queue[txn_idx];
                bit [ADDR_WIDTH-1:0] beat_addr;
                bit is_last;

                beat_addr = calc_beat_addr(txn.addr, txn.size, txn.burst, txn.beat_cnt);

                // Use direct signal access to read wdata and wstrb
                // At #0.1 after posedge, NBA updates have completed.

                // 按字节写入内存
                for (int i = 0; i < STRB_WIDTH; i++) begin
                    if (vif.wstrb[i]) begin
                        memory[beat_addr + i] = vif.wdata[i*8 +: 8];
                    end
                end

                // 使用beat计数判断是否最后一个beat
                is_last = (txn.beat_cnt == txn.len);

                `uvm_info("SLV_DRV", $sformatf("W beat %0d: ADDR=0x%08h, DATA=0x%016h, ID=0x%0h, WLAST=%b",
                          txn.beat_cnt, beat_addr, vif.wdata, txn.id, is_last), UVM_MEDIUM)

                wr_queue[txn_idx].beat_cnt++;

                if (is_last) begin
                    wr_queue[txn_idx].wlast_seen = 1;
                    // For last beat, wait for next posedge to ensure FSM sees wlast
                    @(posedge vif.clk);
                end
            end

            // 步骤7: Deassert wready
            vif.wready = 1'b0;
        end
    endtask

    // ========================================================================
    // Handle B Channel
    // ========================================================================
    task handle_b_channel();
        forever begin
            // 等待写队列有完成的事务 - 使用轮询避免竞争条件
            // 只使用wlast_seen作为完成条件，避免beat_cnt > len造成的竞争
            while (!(wr_queue.size() > 0 && wr_queue[0].wlast_seen)) begin
                @(posedge vif.clk);
            end

            // 随机延迟
            if (enable_random_backpressure) begin
                repeat ($urandom_range(b_delay_min, b_delay_max)) @(posedge vif.clk);
            end

            begin
                wr_txn_t txn = wr_queue.pop_front();

                vif.slv_drv_cb.bvalid <= 1'b1;
                vif.slv_drv_cb.bid    <= txn.id;
                vif.slv_drv_cb.bresp  <= 2'b00;  // OKAY

                `uvm_info("SLV_DRV", $sformatf("B sending: ID=0x%0h, beat_cnt=%0d, len=%0d",
                          txn.id, txn.beat_cnt, txn.len), UVM_MEDIUM)

                @(posedge vif.clk);
                while (!vif.slv_drv_cb.bready) @(posedge vif.clk);

                `uvm_info("SLV_DRV", $sformatf("B sent: ID=0x%0h, RESP=OKAY", txn.id), UVM_MEDIUM)

                vif.slv_drv_cb.bvalid <= 1'b0;
            end
        end
    endtask

    // ========================================================================
    // Handle AR Channel
    // ========================================================================
    task handle_ar_channel();
        forever begin
            bit [ID_WIDTH-1:0]   rid;
            bit [ADDR_WIDTH-1:0] raddr;
            bit [7:0]            rlen;
            bit [2:0]            rsize;
            bit [1:0]            rburst;

            // 随机延迟
            if (enable_random_backpressure) begin
                repeat ($urandom_range(ar_delay_min, ar_delay_max)) @(posedge vif.clk);
            end

            // Use direct assignment for immediate RTL visibility
            vif.arready = 1'b1;

            // Wait for arvalid - use direct signal access to handle arbitration switching.
            // When both masters request same slave, arbiter may switch grants between cycles.
            // Clocking block #1step would capture stale data from previous grant winner.
            //
            // IMPORTANT: Use negedge sampling to capture stable mux output.
            // At posedge: arbiter grant updates (registered), then mux updates (combinational)
            // At negedge: signals have stabilized for half a clock period
            // This avoids race conditions with combinational grant/mux logic.
            @(negedge vif.clk);
            while (!vif.arvalid) begin
                vif.arready = 1'b1;  // Keep arready asserted
                @(negedge vif.clk);
            end

            // Capture AR info at negedge when signals are stable
            rid    = vif.arid;
            raddr  = vif.araddr;
            rlen   = vif.arlen;
            rsize  = vif.arsize;
            rburst = vif.arburst;

            `uvm_info("SLV_DRV", $sformatf("AR received: ID=0x%0h, ADDR=0x%08h, LEN=%0d",
                      rid, raddr, rlen), UVM_MEDIUM)

            // Wait for next posedge and then deassert arready
            // This ensures the handshake is properly registered
            @(posedge vif.clk);
            vif.arready = 1'b0;

            // 发送R数据
            send_r_data(rid, raddr, rlen, rsize, rburst);
        end
    endtask

    // ========================================================================
    // Send R Data
    // ========================================================================
    task send_r_data(
        bit [ID_WIDTH-1:0]   rid,
        bit [ADDR_WIDTH-1:0] raddr,
        bit [7:0]            rlen,
        bit [2:0]            rsize,
        bit [1:0]            rburst
    );
        for (int beat = 0; beat <= rlen; beat++) begin
            bit [ADDR_WIDTH-1:0] beat_addr;
            bit [DATA_WIDTH-1:0] rdata;
            int wait_cnt;

            beat_addr = calc_beat_addr(raddr, rsize, rburst, beat);

            // 从内存读取
            rdata = '0;
            for (int i = 0; i < STRB_WIDTH; i++) begin
                if (memory.exists(beat_addr + i)) begin
                    rdata[i*8 +: 8] = memory[beat_addr + i];
                end else begin
                    rdata[i*8 +: 8] = 8'hXX;  // 未初始化
                end
            end

            // 随机延迟
            if (enable_random_backpressure) begin
                repeat ($urandom_range(r_delay_min, r_delay_max)) @(posedge vif.clk);
            end

            // Use direct assignment for all R channel signals for immediate RTL visibility
            vif.rvalid = 1'b1;
            vif.rid    = rid;
            vif.rdata  = rdata;
            vif.rresp  = 2'b00;  // OKAY
            vif.rlast  = (beat == rlen);

            // Wait for handshake: rvalid && rready
            // Use clocking block to sample rready at posedge
            @(posedge vif.clk);
            wait_cnt = 0;
            while (!vif.slv_drv_cb.rready) begin
                wait_cnt++;
                if (wait_cnt > 100) begin
                    `uvm_info("SLV_DRV", $sformatf("R beat %0d waiting for rready (cnt=%0d)",
                              beat, wait_cnt), UVM_MEDIUM)
                    wait_cnt = 0;
                end
                @(posedge vif.clk);
            end

            `uvm_info("SLV_DRV", $sformatf("R beat %0d: ID=0x%0h, DATA=0x%016h, LAST=%0b",
                      beat, rid, rdata, (beat == rlen)), UVM_MEDIUM)

            vif.rvalid = 1'b0;
        end
    endtask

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
        bit [ADDR_WIDTH-1:0] beat_addr;
        int unsigned         incr;

        // 对齐地址
        aligned_addr = start_addr & ~((1 << size) - 1);
        incr = 1 << size;

        case (burst)
            2'b00: begin  // FIXED
                beat_addr = aligned_addr;
            end
            2'b01: begin  // INCR
                beat_addr = aligned_addr + beat_num * incr;
            end
            2'b10: begin  // WRAP
                // 简化: 假设wrap边界正确
                beat_addr = aligned_addr + beat_num * incr;
            end
            default: begin
                beat_addr = aligned_addr;
            end
        endcase

        return beat_addr;
    endfunction

    // ========================================================================
    // Memory Access Functions (for testbench use)
    // ========================================================================
    function void write_memory(bit [ADDR_WIDTH-1:0] addr, bit [7:0] data);
        memory[addr] = data;
    endfunction

    function bit [7:0] read_memory(bit [ADDR_WIDTH-1:0] addr);
        if (memory.exists(addr)) begin
            return memory[addr];
        end else begin
            return 8'hXX;
        end
    endfunction

    function void init_memory(bit [ADDR_WIDTH-1:0] start_addr, int unsigned size, bit [7:0] init_val = 8'h00);
        for (int i = 0; i < size; i++) begin
            memory[start_addr + i] = init_val;
        end
    endfunction

endclass
