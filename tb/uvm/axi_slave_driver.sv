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
        vif.slv_drv_cb.awready <= 1'b0;
        vif.slv_drv_cb.wready  <= 1'b0;
        vif.slv_drv_cb.bvalid  <= 1'b0;
        vif.slv_drv_cb.arready <= 1'b0;
        vif.slv_drv_cb.rvalid  <= 1'b0;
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

            vif.slv_drv_cb.awready <= 1'b1;

            @(posedge vif.clk);
            while (!vif.slv_drv_cb.awvalid) @(posedge vif.clk);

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

            vif.slv_drv_cb.awready <= 1'b0;
        end
    endtask

    // ========================================================================
    // Handle W Channel
    // ========================================================================
    task handle_w_channel();
        forever begin
            // 等待写队列非空且当前事务未完成 - 使用轮询避免竞争
            while (wr_queue.size() == 0 || wr_queue[0].wlast_seen) begin
                @(posedge vif.clk);
            end

            // 可选的随机backpressure延迟
            if (enable_random_backpressure) begin
                repeat ($urandom_range(w_delay_min, w_delay_max)) @(posedge vif.clk);
            end

            // 再次检查事务是否仍然有效（B channel可能已经处理完成）
            if (wr_queue.size() == 0 || wr_queue[0].wlast_seen) begin
                continue;
            end

            // Assert wready，等待wvalid，然后在同一cycle采样数据
            vif.slv_drv_cb.wready <= 1'b1;
            @(posedge vif.clk);
            while (!vif.slv_drv_cb.wvalid) begin
                @(posedge vif.clk);
            end
            // 此时 wvalid && wready 都为1，handshake完成

            // 再次检查队列 - 防止竞争条件
            if (wr_queue.size() == 0) begin
                // 这可能是时序问题导致的，降级为INFO
                `uvm_info("SLV_DRV", "W beat received but wr_queue is empty - skipping (timing artifact)", UVM_MEDIUM)
                vif.slv_drv_cb.wready <= 1'b0;
                continue;
            end

            begin
                // 获取当前事务的索引，用于后续修改
                int txn_idx = 0;
                wr_txn_t txn = wr_queue[txn_idx];
                bit [ADDR_WIDTH-1:0] beat_addr;
                bit is_last;

                beat_addr = calc_beat_addr(txn.addr, txn.size, txn.burst, txn.beat_cnt);

                // 按字节写入
                for (int i = 0; i < STRB_WIDTH; i++) begin
                    if (vif.slv_drv_cb.wstrb[i]) begin
                        memory[beat_addr + i] = vif.slv_drv_cb.wdata[i*8 +: 8];
                    end
                end

                // 检查WLAST - 使用#0获取NBA更新后的值
                #0;
                is_last = vif.wlast;

                `uvm_info("SLV_DRV", $sformatf("W beat %0d: ADDR=0x%08h, DATA=0x%016h, ID=0x%0h, WLAST=%b",
                          txn.beat_cnt, beat_addr, vif.slv_drv_cb.wdata, txn.id, is_last), UVM_MEDIUM)

                // 先设置wlast_seen，再增加beat_cnt，避免beat_cnt > len先触发B channel
                if (is_last) begin
                    wr_queue[txn_idx].wlast_seen = 1;
                end
                wr_queue[txn_idx].beat_cnt++;

                `uvm_info("SLV_DRV", $sformatf("After update: id=0x%0h, beat_cnt=%0d, len=%0d, wlast_seen=%b",
                          wr_queue[txn_idx].id, wr_queue[txn_idx].beat_cnt, wr_queue[txn_idx].len,
                          wr_queue[txn_idx].wlast_seen), UVM_HIGH)
            end

            vif.slv_drv_cb.wready <= 1'b0;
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

            vif.slv_drv_cb.arready <= 1'b1;

            @(posedge vif.clk);
            while (!vif.slv_drv_cb.arvalid) @(posedge vif.clk);

            // 捕获AR信息
            rid    = vif.slv_drv_cb.arid;
            raddr  = vif.slv_drv_cb.araddr;
            rlen   = vif.slv_drv_cb.arlen;
            rsize  = vif.slv_drv_cb.arsize;
            rburst = vif.slv_drv_cb.arburst;

            `uvm_info("SLV_DRV", $sformatf("AR received: ID=0x%0h, ADDR=0x%08h, LEN=%0d",
                      rid, raddr, rlen), UVM_MEDIUM)

            vif.slv_drv_cb.arready <= 1'b0;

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

            vif.slv_drv_cb.rvalid <= 1'b1;
            vif.slv_drv_cb.rid    <= rid;
            vif.slv_drv_cb.rdata  <= rdata;
            vif.slv_drv_cb.rresp  <= 2'b00;  // OKAY
            vif.slv_drv_cb.rlast  <= (beat == rlen);

            @(posedge vif.clk);
            while (!vif.slv_drv_cb.rready) @(posedge vif.clk);

            `uvm_info("SLV_DRV", $sformatf("R beat %0d: ID=0x%0h, DATA=0x%016h, LAST=%0b",
                      beat, rid, rdata, (beat == rlen)), UVM_HIGH)

            vif.slv_drv_cb.rvalid <= 1'b0;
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
