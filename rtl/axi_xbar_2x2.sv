// ============================================================================
// axi_xbar_2x2.sv - AXI4 2x2 Crossbar 顶层模块
// ============================================================================

module axi_xbar_2x2
    import axi_xbar_pkg::*;
#(
    parameter int unsigned P_ADDR_WIDTH = ADDR_WIDTH,
    parameter int unsigned P_DATA_WIDTH = DATA_WIDTH,
    parameter int unsigned P_ID_WIDTH   = ID_WIDTH,
    parameter int unsigned P_STRB_WIDTH = P_DATA_WIDTH / 8,
    parameter int unsigned P_SID_WIDTH  = P_ID_WIDTH + 1   // Slave侧ID宽度
)(
    input  logic                        clk,
    input  logic                        rst_n,

    // ========================================================================
    // Master 0 Interface
    // ========================================================================
    // AW Channel
    input  logic                        m0_awvalid,
    output logic                        m0_awready,
    input  logic [P_ID_WIDTH-1:0]       m0_awid,
    input  logic [P_ADDR_WIDTH-1:0]     m0_awaddr,
    input  logic [7:0]                  m0_awlen,
    input  logic [2:0]                  m0_awsize,
    input  logic [1:0]                  m0_awburst,
    input  logic                        m0_awlock,
    input  logic [3:0]                  m0_awcache,
    input  logic [2:0]                  m0_awprot,
    input  logic [3:0]                  m0_awqos,
    input  logic [3:0]                  m0_awregion,

    // W Channel
    input  logic                        m0_wvalid,
    output logic                        m0_wready,
    input  logic [P_DATA_WIDTH-1:0]     m0_wdata,
    input  logic [P_STRB_WIDTH-1:0]     m0_wstrb,
    input  logic                        m0_wlast,

    // B Channel
    output logic                        m0_bvalid,
    input  logic                        m0_bready,
    output logic [P_ID_WIDTH-1:0]       m0_bid,
    output logic [1:0]                  m0_bresp,

    // AR Channel
    input  logic                        m0_arvalid,
    output logic                        m0_arready,
    input  logic [P_ID_WIDTH-1:0]       m0_arid,
    input  logic [P_ADDR_WIDTH-1:0]     m0_araddr,
    input  logic [7:0]                  m0_arlen,
    input  logic [2:0]                  m0_arsize,
    input  logic [1:0]                  m0_arburst,
    input  logic                        m0_arlock,
    input  logic [3:0]                  m0_arcache,
    input  logic [2:0]                  m0_arprot,
    input  logic [3:0]                  m0_arqos,
    input  logic [3:0]                  m0_arregion,

    // R Channel
    output logic                        m0_rvalid,
    input  logic                        m0_rready,
    output logic [P_ID_WIDTH-1:0]       m0_rid,
    output logic [P_DATA_WIDTH-1:0]     m0_rdata,
    output logic [1:0]                  m0_rresp,
    output logic                        m0_rlast,

    // ========================================================================
    // Master 1 Interface
    // ========================================================================
    input  logic                        m1_awvalid,
    output logic                        m1_awready,
    input  logic [P_ID_WIDTH-1:0]       m1_awid,
    input  logic [P_ADDR_WIDTH-1:0]     m1_awaddr,
    input  logic [7:0]                  m1_awlen,
    input  logic [2:0]                  m1_awsize,
    input  logic [1:0]                  m1_awburst,
    input  logic                        m1_awlock,
    input  logic [3:0]                  m1_awcache,
    input  logic [2:0]                  m1_awprot,
    input  logic [3:0]                  m1_awqos,
    input  logic [3:0]                  m1_awregion,

    input  logic                        m1_wvalid,
    output logic                        m1_wready,
    input  logic [P_DATA_WIDTH-1:0]     m1_wdata,
    input  logic [P_STRB_WIDTH-1:0]     m1_wstrb,
    input  logic                        m1_wlast,

    output logic                        m1_bvalid,
    input  logic                        m1_bready,
    output logic [P_ID_WIDTH-1:0]       m1_bid,
    output logic [1:0]                  m1_bresp,

    input  logic                        m1_arvalid,
    output logic                        m1_arready,
    input  logic [P_ID_WIDTH-1:0]       m1_arid,
    input  logic [P_ADDR_WIDTH-1:0]     m1_araddr,
    input  logic [7:0]                  m1_arlen,
    input  logic [2:0]                  m1_arsize,
    input  logic [1:0]                  m1_arburst,
    input  logic                        m1_arlock,
    input  logic [3:0]                  m1_arcache,
    input  logic [2:0]                  m1_arprot,
    input  logic [3:0]                  m1_arqos,
    input  logic [3:0]                  m1_arregion,

    output logic                        m1_rvalid,
    input  logic                        m1_rready,
    output logic [P_ID_WIDTH-1:0]       m1_rid,
    output logic [P_DATA_WIDTH-1:0]     m1_rdata,
    output logic [1:0]                  m1_rresp,
    output logic                        m1_rlast,

    // ========================================================================
    // Slave 0 Interface
    // ========================================================================
    output logic                        s0_awvalid,
    input  logic                        s0_awready,
    output logic [P_SID_WIDTH-1:0]      s0_awid,
    output logic [P_ADDR_WIDTH-1:0]     s0_awaddr,
    output logic [7:0]                  s0_awlen,
    output logic [2:0]                  s0_awsize,
    output logic [1:0]                  s0_awburst,
    output logic                        s0_awlock,
    output logic [3:0]                  s0_awcache,
    output logic [2:0]                  s0_awprot,
    output logic [3:0]                  s0_awqos,
    output logic [3:0]                  s0_awregion,

    output logic                        s0_wvalid,
    input  logic                        s0_wready,
    output logic [P_DATA_WIDTH-1:0]     s0_wdata,
    output logic [P_STRB_WIDTH-1:0]     s0_wstrb,
    output logic                        s0_wlast,

    input  logic                        s0_bvalid,
    output logic                        s0_bready,
    input  logic [P_SID_WIDTH-1:0]      s0_bid,
    input  logic [1:0]                  s0_bresp,

    output logic                        s0_arvalid,
    input  logic                        s0_arready,
    output logic [P_SID_WIDTH-1:0]      s0_arid,
    output logic [P_ADDR_WIDTH-1:0]     s0_araddr,
    output logic [7:0]                  s0_arlen,
    output logic [2:0]                  s0_arsize,
    output logic [1:0]                  s0_arburst,
    output logic                        s0_arlock,
    output logic [3:0]                  s0_arcache,
    output logic [2:0]                  s0_arprot,
    output logic [3:0]                  s0_arqos,
    output logic [3:0]                  s0_arregion,

    input  logic                        s0_rvalid,
    output logic                        s0_rready,
    input  logic [P_SID_WIDTH-1:0]      s0_rid,
    input  logic [P_DATA_WIDTH-1:0]     s0_rdata,
    input  logic [1:0]                  s0_rresp,
    input  logic                        s0_rlast,

    // ========================================================================
    // Slave 1 Interface
    // ========================================================================
    output logic                        s1_awvalid,
    input  logic                        s1_awready,
    output logic [P_SID_WIDTH-1:0]      s1_awid,
    output logic [P_ADDR_WIDTH-1:0]     s1_awaddr,
    output logic [7:0]                  s1_awlen,
    output logic [2:0]                  s1_awsize,
    output logic [1:0]                  s1_awburst,
    output logic                        s1_awlock,
    output logic [3:0]                  s1_awcache,
    output logic [2:0]                  s1_awprot,
    output logic [3:0]                  s1_awqos,
    output logic [3:0]                  s1_awregion,

    output logic                        s1_wvalid,
    input  logic                        s1_wready,
    output logic [P_DATA_WIDTH-1:0]     s1_wdata,
    output logic [P_STRB_WIDTH-1:0]     s1_wstrb,
    output logic                        s1_wlast,

    input  logic                        s1_bvalid,
    output logic                        s1_bready,
    input  logic [P_SID_WIDTH-1:0]      s1_bid,
    input  logic [1:0]                  s1_bresp,

    output logic                        s1_arvalid,
    input  logic                        s1_arready,
    output logic [P_SID_WIDTH-1:0]      s1_arid,
    output logic [P_ADDR_WIDTH-1:0]     s1_araddr,
    output logic [7:0]                  s1_arlen,
    output logic [2:0]                  s1_arsize,
    output logic [1:0]                  s1_arburst,
    output logic                        s1_arlock,
    output logic [3:0]                  s1_arcache,
    output logic [2:0]                  s1_arprot,
    output logic [3:0]                  s1_arqos,
    output logic [3:0]                  s1_arregion,

    input  logic                        s1_rvalid,
    output logic                        s1_rready,
    input  logic [P_SID_WIDTH-1:0]      s1_rid,
    input  logic [P_DATA_WIDTH-1:0]     s1_rdata,
    input  logic [1:0]                  s1_rresp,
    input  logic                        s1_rlast
);

    // ========================================================================
    // 内部信号
    // ========================================================================

    // AR地址译码
    logic m0_ar_sel_s0, m0_ar_sel_s1, m0_ar_decode_err;
    logic m1_ar_sel_s0, m1_ar_sel_s1, m1_ar_decode_err;

    // AW地址译码
    logic m0_aw_sel_s0, m0_aw_sel_s1, m0_aw_decode_err;
    logic m1_aw_sel_s0, m1_aw_sel_s1, m1_aw_decode_err;

    // AR仲裁 (每Slave)
    logic [1:0] s0_ar_req, s0_ar_grant;
    logic       s0_ar_grant_valid;
    logic [1:0] s1_ar_req, s1_ar_grant;
    logic       s1_ar_grant_valid;

    // AW仲裁 (每Slave)
    logic [1:0] s0_aw_req, s0_aw_grant;
    logic       s0_aw_grant_valid;
    logic [1:0] s1_aw_req, s1_aw_grant;
    logic       s1_aw_grant_valid;

    // 写锁定状态
    logic            s0_w_locked, s0_w_owner, s0_aw_block, s0_aw_handshake;
    wr_lock_state_e  s0_wr_state;
    logic            s1_w_locked, s1_w_owner, s1_aw_block, s1_aw_handshake;
    wr_lock_state_e  s1_wr_state;

    // R通道路由
    logic s0_r_to_m0, s0_r_to_m1;
    logic s1_r_to_m0, s1_r_to_m1;

    // B通道路由
    logic s0_b_to_m0, s0_b_to_m1;
    logic s1_b_to_m0, s1_b_to_m1;

    // R合并 (3个源: S0, S1, DECERR)
    localparam int unsigned R_MERGE_WIDTH = P_DATA_WIDTH + P_SID_WIDTH + 2 + 1; // data + id + resp + last
    logic [2:0]                   m0_r_src_valid, m0_r_src_ready;
    logic [R_MERGE_WIDTH-1:0]     m0_r_src_data [3];
    logic [R_MERGE_WIDTH-1:0]     m0_r_merged;
    logic                         m0_r_merged_valid;

    logic [2:0]                   m1_r_src_valid, m1_r_src_ready;
    logic [R_MERGE_WIDTH-1:0]     m1_r_src_data [3];
    logic [R_MERGE_WIDTH-1:0]     m1_r_merged;
    logic                         m1_r_merged_valid;

    // B合并 (3个源: S0, S1, DECERR)
    localparam int unsigned B_MERGE_WIDTH = P_SID_WIDTH + 2; // id + resp
    logic [2:0]                   m0_b_src_valid, m0_b_src_ready;
    logic [B_MERGE_WIDTH-1:0]     m0_b_src_data [3];
    logic [B_MERGE_WIDTH-1:0]     m0_b_merged;
    logic                         m0_b_merged_valid;

    logic [2:0]                   m1_b_src_valid, m1_b_src_ready;
    logic [B_MERGE_WIDTH-1:0]     m1_b_src_data [3];
    logic [B_MERGE_WIDTH-1:0]     m1_b_merged;
    logic                         m1_b_merged_valid;

    // DECERR slave 接口信号
    // M0 DECERR slave
    logic                     m0_decerr_ar_valid, m0_decerr_ar_ready;
    logic [P_ID_WIDTH-1:0]    m0_decerr_ar_id;
    logic [7:0]               m0_decerr_ar_len;
    logic                     m0_decerr_r_valid, m0_decerr_r_ready;
    logic [P_ID_WIDTH-1:0]    m0_decerr_r_id;
    logic [P_DATA_WIDTH-1:0]  m0_decerr_r_data;
    logic [1:0]               m0_decerr_r_resp;
    logic                     m0_decerr_r_last;
    logic                     m0_decerr_aw_valid, m0_decerr_aw_ready;
    logic [P_ID_WIDTH-1:0]    m0_decerr_aw_id;
    logic                     m0_decerr_w_valid, m0_decerr_w_ready;
    logic                     m0_decerr_w_last;
    logic                     m0_decerr_b_valid, m0_decerr_b_ready;
    logic [P_ID_WIDTH-1:0]    m0_decerr_b_id;
    logic [1:0]               m0_decerr_b_resp;

    // M1 DECERR slave
    logic                     m1_decerr_ar_valid, m1_decerr_ar_ready;
    logic [P_ID_WIDTH-1:0]    m1_decerr_ar_id;
    logic [7:0]               m1_decerr_ar_len;
    logic                     m1_decerr_r_valid, m1_decerr_r_ready;
    logic [P_ID_WIDTH-1:0]    m1_decerr_r_id;
    logic [P_DATA_WIDTH-1:0]  m1_decerr_r_data;
    logic [1:0]               m1_decerr_r_resp;
    logic                     m1_decerr_r_last;
    logic                     m1_decerr_aw_valid, m1_decerr_aw_ready;
    logic [P_ID_WIDTH-1:0]    m1_decerr_aw_id;
    logic                     m1_decerr_w_valid, m1_decerr_w_ready;
    logic                     m1_decerr_w_last;
    logic                     m1_decerr_b_valid, m1_decerr_b_ready;
    logic [P_ID_WIDTH-1:0]    m1_decerr_b_id;
    logic [1:0]               m1_decerr_b_resp;

    // M0的目标Slave跟踪 (用于W通道路由)
    logic m0_w_to_s0, m0_w_to_s1;
    logic m1_w_to_s0, m1_w_to_s1;

    // Decode error write tracking (W routing needs to persist after AW handshake)
    logic m0_decerr_wr_active_q;  // M0 has pending decode error write
    logic m1_decerr_wr_active_q;  // M1 has pending decode error write

    // ========================================================================
    // 地址译码实例
    // ========================================================================

    addr_decode u_m0_ar_decode (
        .addr       (m0_araddr),
        .sel_s0     (m0_ar_sel_s0),
        .sel_s1     (m0_ar_sel_s1),
        .decode_err (m0_ar_decode_err)
    );

    addr_decode u_m1_ar_decode (
        .addr       (m1_araddr),
        .sel_s0     (m1_ar_sel_s0),
        .sel_s1     (m1_ar_sel_s1),
        .decode_err (m1_ar_decode_err)
    );

    addr_decode u_m0_aw_decode (
        .addr       (m0_awaddr),
        .sel_s0     (m0_aw_sel_s0),
        .sel_s1     (m0_aw_sel_s1),
        .decode_err (m0_aw_decode_err)
    );

    addr_decode u_m1_aw_decode (
        .addr       (m1_awaddr),
        .sel_s0     (m1_aw_sel_s0),
        .sel_s1     (m1_aw_sel_s1),
        .decode_err (m1_aw_decode_err)
    );

    // ========================================================================
    // DECERR Slave 实例化
    // ========================================================================

    // M0 的 decode error 处理
    assign m0_decerr_ar_valid = m0_arvalid && m0_ar_decode_err;
    assign m0_decerr_ar_id    = m0_arid;
    assign m0_decerr_ar_len   = m0_arlen;
    assign m0_decerr_aw_valid = m0_awvalid && m0_aw_decode_err;
    assign m0_decerr_aw_id    = m0_awid;
    assign m0_decerr_w_valid  = m0_wvalid && m0_decerr_wr_active_q;  // 使用跟踪寄存器
    assign m0_decerr_w_last   = m0_wlast;

    decerr_slave #(
        .ID_WIDTH   (P_ID_WIDTH),
        .DATA_WIDTH (P_DATA_WIDTH),
        .ADDR_WIDTH (P_ADDR_WIDTH)
    ) u_m0_decerr (
        .clk        (clk),
        .rst_n      (rst_n),
        .ar_valid   (m0_decerr_ar_valid),
        .ar_ready   (m0_decerr_ar_ready),
        .ar_id      (m0_decerr_ar_id),
        .ar_len     (m0_decerr_ar_len),
        .r_valid    (m0_decerr_r_valid),
        .r_ready    (m0_decerr_r_ready),
        .r_id       (m0_decerr_r_id),
        .r_data     (m0_decerr_r_data),
        .r_resp     (m0_decerr_r_resp),
        .r_last     (m0_decerr_r_last),
        .aw_valid   (m0_decerr_aw_valid),
        .aw_ready   (m0_decerr_aw_ready),
        .aw_id      (m0_decerr_aw_id),
        .w_valid    (m0_decerr_w_valid),
        .w_ready    (m0_decerr_w_ready),
        .w_last     (m0_decerr_w_last),
        .b_valid    (m0_decerr_b_valid),
        .b_ready    (m0_decerr_b_ready),
        .b_id       (m0_decerr_b_id),
        .b_resp     (m0_decerr_b_resp)
    );

    // M1 的 decode error 处理
    assign m1_decerr_ar_valid = m1_arvalid && m1_ar_decode_err;
    assign m1_decerr_ar_id    = m1_arid;
    assign m1_decerr_ar_len   = m1_arlen;
    assign m1_decerr_aw_valid = m1_awvalid && m1_aw_decode_err;
    assign m1_decerr_aw_id    = m1_awid;
    assign m1_decerr_w_valid  = m1_wvalid && m1_decerr_wr_active_q;  // 使用跟踪寄存器
    assign m1_decerr_w_last   = m1_wlast;

    decerr_slave #(
        .ID_WIDTH   (P_ID_WIDTH),
        .DATA_WIDTH (P_DATA_WIDTH),
        .ADDR_WIDTH (P_ADDR_WIDTH)
    ) u_m1_decerr (
        .clk        (clk),
        .rst_n      (rst_n),
        .ar_valid   (m1_decerr_ar_valid),
        .ar_ready   (m1_decerr_ar_ready),
        .ar_id      (m1_decerr_ar_id),
        .ar_len     (m1_decerr_ar_len),
        .r_valid    (m1_decerr_r_valid),
        .r_ready    (m1_decerr_r_ready),
        .r_id       (m1_decerr_r_id),
        .r_data     (m1_decerr_r_data),
        .r_resp     (m1_decerr_r_resp),
        .r_last     (m1_decerr_r_last),
        .aw_valid   (m1_decerr_aw_valid),
        .aw_ready   (m1_decerr_aw_ready),
        .aw_id      (m1_decerr_aw_id),
        .w_valid    (m1_decerr_w_valid),
        .w_ready    (m1_decerr_w_ready),
        .w_last     (m1_decerr_w_last),
        .b_valid    (m1_decerr_b_valid),
        .b_ready    (m1_decerr_b_ready),
        .b_id       (m1_decerr_b_id),
        .b_resp     (m1_decerr_b_resp)
    );

    // Decode error write tracking FSM
    // Set when decode error AW handshake, clear when wlast handshake
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            m0_decerr_wr_active_q <= 1'b0;
        end else begin
            if (m0_decerr_aw_valid && m0_decerr_aw_ready) begin
                // Decode error AW accepted
                m0_decerr_wr_active_q <= 1'b1;
            end else if (m0_decerr_wr_active_q && m0_wvalid && m0_decerr_w_ready && m0_wlast) begin
                // Last W beat for decode error write completed
                m0_decerr_wr_active_q <= 1'b0;
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            m1_decerr_wr_active_q <= 1'b0;
        end else begin
            if (m1_decerr_aw_valid && m1_decerr_aw_ready) begin
                m1_decerr_wr_active_q <= 1'b1;
            end else if (m1_decerr_wr_active_q && m1_wvalid && m1_decerr_w_ready && m1_wlast) begin
                m1_decerr_wr_active_q <= 1'b0;
            end
        end
    end

    // ========================================================================
    // AR通道仲裁与路由
    // ========================================================================

    // S0 AR请求
    assign s0_ar_req[0] = m0_arvalid && m0_ar_sel_s0;
    assign s0_ar_req[1] = m1_arvalid && m1_ar_sel_s0;

    arbiter_rr #(.NUM_REQ(2)) u_s0_ar_arb (
        .clk         (clk),
        .rst_n       (rst_n),
        .req         (s0_ar_req),
        .ready       (s0_arready),
        .grant       (s0_ar_grant),
        .grant_valid (s0_ar_grant_valid)
    );

    // S1 AR请求
    assign s1_ar_req[0] = m0_arvalid && m0_ar_sel_s1;
    assign s1_ar_req[1] = m1_arvalid && m1_ar_sel_s1;

    arbiter_rr #(.NUM_REQ(2)) u_s1_ar_arb (
        .clk         (clk),
        .rst_n       (rst_n),
        .req         (s1_ar_req),
        .ready       (s1_arready),
        .grant       (s1_ar_grant),
        .grant_valid (s1_ar_grant_valid)
    );

    // S0 AR输出 MUX
    always_comb begin
        if (s0_ar_grant[0]) begin
            s0_arvalid  = m0_arvalid && m0_ar_sel_s0;
            s0_arid     = {1'b0, m0_arid};
            s0_araddr   = m0_araddr;
            s0_arlen    = m0_arlen;
            s0_arsize   = m0_arsize;
            s0_arburst  = m0_arburst;
            s0_arlock   = m0_arlock;
            s0_arcache  = m0_arcache;
            s0_arprot   = m0_arprot;
            s0_arqos    = m0_arqos;
            s0_arregion = m0_arregion;
        end else if (s0_ar_grant[1]) begin
            s0_arvalid  = m1_arvalid && m1_ar_sel_s0;
            s0_arid     = {1'b1, m1_arid};
            s0_araddr   = m1_araddr;
            s0_arlen    = m1_arlen;
            s0_arsize   = m1_arsize;
            s0_arburst  = m1_arburst;
            s0_arlock   = m1_arlock;
            s0_arcache  = m1_arcache;
            s0_arprot   = m1_arprot;
            s0_arqos    = m1_arqos;
            s0_arregion = m1_arregion;
        end else begin
            s0_arvalid  = 1'b0;
            s0_arid     = '0;
            s0_araddr   = '0;
            s0_arlen    = '0;
            s0_arsize   = '0;
            s0_arburst  = '0;
            s0_arlock   = '0;
            s0_arcache  = '0;
            s0_arprot   = '0;
            s0_arqos    = '0;
            s0_arregion = '0;
        end
    end

    // S1 AR输出 MUX
    always_comb begin
        if (s1_ar_grant[0]) begin
            s1_arvalid  = m0_arvalid && m0_ar_sel_s1;
            s1_arid     = {1'b0, m0_arid};
            s1_araddr   = m0_araddr;
            s1_arlen    = m0_arlen;
            s1_arsize   = m0_arsize;
            s1_arburst  = m0_arburst;
            s1_arlock   = m0_arlock;
            s1_arcache  = m0_arcache;
            s1_arprot   = m0_arprot;
            s1_arqos    = m0_arqos;
            s1_arregion = m0_arregion;
        end else if (s1_ar_grant[1]) begin
            s1_arvalid  = m1_arvalid && m1_ar_sel_s1;
            s1_arid     = {1'b1, m1_arid};
            s1_araddr   = m1_araddr;
            s1_arlen    = m1_arlen;
            s1_arsize   = m1_arsize;
            s1_arburst  = m1_arburst;
            s1_arlock   = m1_arlock;
            s1_arcache  = m1_arcache;
            s1_arprot   = m1_arprot;
            s1_arqos    = m1_arqos;
            s1_arregion = m1_arregion;
        end else begin
            s1_arvalid  = 1'b0;
            s1_arid     = '0;
            s1_araddr   = '0;
            s1_arlen    = '0;
            s1_arsize   = '0;
            s1_arburst  = '0;
            s1_arlock   = '0;
            s1_arcache  = '0;
            s1_arprot   = '0;
            s1_arqos    = '0;
            s1_arregion = '0;
        end
    end

    // ARREADY 反馈给 Master
    assign m0_arready = (m0_ar_sel_s0 && s0_ar_grant[0] && s0_arready) ||
                        (m0_ar_sel_s1 && s1_ar_grant[0] && s1_arready) ||
                        (m0_ar_decode_err && m0_decerr_ar_ready);

    assign m1_arready = (m1_ar_sel_s0 && s0_ar_grant[1] && s0_arready) ||
                        (m1_ar_sel_s1 && s1_ar_grant[1] && s1_arready) ||
                        (m1_ar_decode_err && m1_decerr_ar_ready);

    // ========================================================================
    // AW通道仲裁与路由
    // ========================================================================

    // S0 AW请求 (写锁定期间阻塞)
    assign s0_aw_req[0] = m0_awvalid && m0_aw_sel_s0 && !s0_aw_block;
    assign s0_aw_req[1] = m1_awvalid && m1_aw_sel_s0 && !s0_aw_block;

    arbiter_rr #(.NUM_REQ(2)) u_s0_aw_arb (
        .clk         (clk),
        .rst_n       (rst_n),
        .req         (s0_aw_req),
        .ready       (s0_awready),
        .grant       (s0_aw_grant),
        .grant_valid (s0_aw_grant_valid)
    );

    // S1 AW请求
    assign s1_aw_req[0] = m0_awvalid && m0_aw_sel_s1 && !s1_aw_block;
    assign s1_aw_req[1] = m1_awvalid && m1_aw_sel_s1 && !s1_aw_block;

    arbiter_rr #(.NUM_REQ(2)) u_s1_aw_arb (
        .clk         (clk),
        .rst_n       (rst_n),
        .req         (s1_aw_req),
        .ready       (s1_awready),
        .grant       (s1_aw_grant),
        .grant_valid (s1_aw_grant_valid)
    );

    // 写锁定FSM
    // S0 W信号 (取决于owner)
    logic s0_w_valid_int, s0_w_ready_int, s0_w_last_int;

    write_lock_fsm u_s0_wr_fsm (
        .clk            (clk),
        .rst_n          (rst_n),
        .aw_valid       (s0_aw_grant_valid),
        .aw_ready       (s0_awready),
        .aw_winner      (s0_aw_grant[1]),
        .w_valid        (s0_w_valid_int),
        .w_ready        (s0_wready),
        .w_last         (s0_w_last_int),
        .w_locked       (s0_w_locked),
        .w_owner        (s0_w_owner),
        .aw_block       (s0_aw_block),
        .aw_handshake   (s0_aw_handshake),
        .state_out      (s0_wr_state)
    );

    logic s1_w_valid_int, s1_w_ready_int, s1_w_last_int;

    write_lock_fsm u_s1_wr_fsm (
        .clk            (clk),
        .rst_n          (rst_n),
        .aw_valid       (s1_aw_grant_valid),
        .aw_ready       (s1_awready),
        .aw_winner      (s1_aw_grant[1]),
        .w_valid        (s1_w_valid_int),
        .w_ready        (s1_wready),
        .w_last         (s1_w_last_int),
        .w_locked       (s1_w_locked),
        .w_owner        (s1_w_owner),
        .aw_block       (s1_aw_block),
        .aw_handshake   (s1_aw_handshake),
        .state_out      (s1_wr_state)
    );

    // Bug #17 fix: 握手延迟寄存器
    // 在AW握手发生后的下一个cycle，阻止其他Master获得awready
    // 这确保在FSM状态更新生效之前，不会有新的错误握手
    logic s0_aw_handshake_q, s1_aw_handshake_q;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s0_aw_handshake_q <= 1'b0;
            s1_aw_handshake_q <= 1'b0;
        end else begin
            s0_aw_handshake_q <= s0_aw_handshake;
            s1_aw_handshake_q <= s1_aw_handshake;
        end
    end

    // S0 AW输出 MUX
    always_comb begin
        if (s0_aw_grant[0]) begin
            s0_awvalid  = m0_awvalid && m0_aw_sel_s0 && !s0_aw_block;
            s0_awid     = {1'b0, m0_awid};
            s0_awaddr   = m0_awaddr;
            s0_awlen    = m0_awlen;
            s0_awsize   = m0_awsize;
            s0_awburst  = m0_awburst;
            s0_awlock   = m0_awlock;
            s0_awcache  = m0_awcache;
            s0_awprot   = m0_awprot;
            s0_awqos    = m0_awqos;
            s0_awregion = m0_awregion;
        end else if (s0_aw_grant[1]) begin
            s0_awvalid  = m1_awvalid && m1_aw_sel_s0 && !s0_aw_block;
            s0_awid     = {1'b1, m1_awid};
            s0_awaddr   = m1_awaddr;
            s0_awlen    = m1_awlen;
            s0_awsize   = m1_awsize;
            s0_awburst  = m1_awburst;
            s0_awlock   = m1_awlock;
            s0_awcache  = m1_awcache;
            s0_awprot   = m1_awprot;
            s0_awqos    = m1_awqos;
            s0_awregion = m1_awregion;
        end else begin
            s0_awvalid  = 1'b0;
            s0_awid     = '0;
            s0_awaddr   = '0;
            s0_awlen    = '0;
            s0_awsize   = '0;
            s0_awburst  = '0;
            s0_awlock   = '0;
            s0_awcache  = '0;
            s0_awprot   = '0;
            s0_awqos    = '0;
            s0_awregion = '0;
        end
    end

    // S1 AW输出 MUX
    always_comb begin
        if (s1_aw_grant[0]) begin
            s1_awvalid  = m0_awvalid && m0_aw_sel_s1 && !s1_aw_block;
            s1_awid     = {1'b0, m0_awid};
            s1_awaddr   = m0_awaddr;
            s1_awlen    = m0_awlen;
            s1_awsize   = m0_awsize;
            s1_awburst  = m0_awburst;
            s1_awlock   = m0_awlock;
            s1_awcache  = m0_awcache;
            s1_awprot   = m0_awprot;
            s1_awqos    = m0_awqos;
            s1_awregion = m0_awregion;
        end else if (s1_aw_grant[1]) begin
            s1_awvalid  = m1_awvalid && m1_aw_sel_s1 && !s1_aw_block;
            s1_awid     = {1'b1, m1_awid};
            s1_awaddr   = m1_awaddr;
            s1_awlen    = m1_awlen;
            s1_awsize   = m1_awsize;
            s1_awburst  = m1_awburst;
            s1_awlock   = m1_awlock;
            s1_awcache  = m1_awcache;
            s1_awprot   = m1_awprot;
            s1_awqos    = m1_awqos;
            s1_awregion = m1_awregion;
        end else begin
            s1_awvalid  = 1'b0;
            s1_awid     = '0;
            s1_awaddr   = '0;
            s1_awlen    = '0;
            s1_awsize   = '0;
            s1_awburst  = '0;
            s1_awlock   = '0;
            s1_awcache  = '0;
            s1_awprot   = '0;
            s1_awqos    = '0;
            s1_awregion = '0;
        end
    end

    // AWREADY 反馈给 Master
    // Bug #17 fix (revised): 只在握手发生的同一cycle阻止另一个Master获得awready
    // 不使用 s0_aw_handshake_q 阻塞，因为：
    // 1. FSM的aw_block在下一周期会自动阻塞新的AW请求
    // 2. s0_aw_handshake_q在NBA region就更新，会错误地阻塞当前正在握手的master
    // 注意：正在握手的Master自己需要能获得awready，所以用grant[0]/grant[1]区分
    logic s0_aw_handshake_block_m0, s0_aw_handshake_block_m1;
    logic s1_aw_handshake_block_m0, s1_aw_handshake_block_m1;

    // M0的awready不应该被M0自己的握手阻塞（通过检查grant[1]来判断是否是M1握手）
    // 只使用组合逻辑，不使用寄存器延迟（FSM aw_block会处理下一周期的阻塞）
    assign s0_aw_handshake_block_m0 = (s0_aw_handshake && s0_aw_grant[1]);
    assign s1_aw_handshake_block_m0 = (s1_aw_handshake && s1_aw_grant[1]);

    // M1的awready不应该被M1自己的握手阻塞（通过检查grant[0]来判断是否是M0握手）
    assign s0_aw_handshake_block_m1 = (s0_aw_handshake && s0_aw_grant[0]);
    assign s1_aw_handshake_block_m1 = (s1_aw_handshake && s1_aw_grant[0]);

    assign m0_awready = (m0_aw_sel_s0 && s0_aw_grant[0] && s0_awready && !s0_aw_block && !s0_aw_handshake_block_m0) ||
                        (m0_aw_sel_s1 && s1_aw_grant[0] && s1_awready && !s1_aw_block && !s1_aw_handshake_block_m0) ||
                        (m0_aw_decode_err && m0_decerr_aw_ready);

    assign m1_awready = (m1_aw_sel_s0 && s0_aw_grant[1] && s0_awready && !s0_aw_block && !s0_aw_handshake_block_m1) ||
                        (m1_aw_sel_s1 && s1_aw_grant[1] && s1_awready && !s1_aw_block && !s1_aw_handshake_block_m1) ||
                        (m1_aw_decode_err && m1_decerr_aw_ready);

    // ========================================================================
    // W通道路由
    // ========================================================================

    // 确定每个Master的W应该发往哪个Slave
    assign m0_w_to_s0 = s0_w_locked && (s0_w_owner == 1'b0);
    assign m0_w_to_s1 = s1_w_locked && (s1_w_owner == 1'b0);
    assign m1_w_to_s0 = s0_w_locked && (s0_w_owner == 1'b1);
    assign m1_w_to_s1 = s1_w_locked && (s1_w_owner == 1'b1);

    // S0 W MUX
    always_comb begin
        if (m0_w_to_s0) begin
            s0_wvalid = m0_wvalid;
            s0_wdata  = m0_wdata;
            s0_wstrb  = m0_wstrb;
            s0_wlast  = m0_wlast;
            s0_w_valid_int = m0_wvalid;
            s0_w_last_int  = m0_wlast;
        end else if (m1_w_to_s0) begin
            s0_wvalid = m1_wvalid;
            s0_wdata  = m1_wdata;
            s0_wstrb  = m1_wstrb;
            s0_wlast  = m1_wlast;
            s0_w_valid_int = m1_wvalid;
            s0_w_last_int  = m1_wlast;
        end else begin
            s0_wvalid = 1'b0;
            s0_wdata  = '0;
            s0_wstrb  = '0;
            s0_wlast  = 1'b0;
            s0_w_valid_int = 1'b0;
            s0_w_last_int  = 1'b0;
        end
    end

    // S1 W MUX
    always_comb begin
        if (m0_w_to_s1) begin
            s1_wvalid = m0_wvalid;
            s1_wdata  = m0_wdata;
            s1_wstrb  = m0_wstrb;
            s1_wlast  = m0_wlast;
            s1_w_valid_int = m0_wvalid;
            s1_w_last_int  = m0_wlast;
        end else if (m1_w_to_s1) begin
            s1_wvalid = m1_wvalid;
            s1_wdata  = m1_wdata;
            s1_wstrb  = m1_wstrb;
            s1_wlast  = m1_wlast;
            s1_w_valid_int = m1_wvalid;
            s1_w_last_int  = m1_wlast;
        end else begin
            s1_wvalid = 1'b0;
            s1_wdata  = '0;
            s1_wstrb  = '0;
            s1_wlast  = 1'b0;
            s1_w_valid_int = 1'b0;
            s1_w_last_int  = 1'b0;
        end
    end

    // WREADY 反馈给 Master (包括decode error情况)
    assign m0_wready = (m0_w_to_s0 && s0_wready) ||
                       (m0_w_to_s1 && s1_wready) ||
                       (m0_decerr_wr_active_q && m0_decerr_w_ready);

    assign m1_wready = (m1_w_to_s0 && s0_wready) ||
                       (m1_w_to_s1 && s1_wready) ||
                       (m1_decerr_wr_active_q && m1_decerr_w_ready);

    // ========================================================================
    // R通道路由与合并
    // ========================================================================

    // 确定R返回目标
    assign s0_r_to_m0 = s0_rvalid && (s0_rid[P_SID_WIDTH-1] == 1'b0);
    assign s0_r_to_m1 = s0_rvalid && (s0_rid[P_SID_WIDTH-1] == 1'b1);
    assign s1_r_to_m0 = s1_rvalid && (s1_rid[P_SID_WIDTH-1] == 1'b0);
    assign s1_r_to_m1 = s1_rvalid && (s1_rid[P_SID_WIDTH-1] == 1'b1);

    // M0 R合并 (S0, S1, DECERR)
    assign m0_r_src_valid[0] = s0_r_to_m0;
    assign m0_r_src_valid[1] = s1_r_to_m0;
    assign m0_r_src_valid[2] = m0_decerr_r_valid;
    assign m0_r_src_data[0]  = {s0_rid, s0_rdata, s0_rresp, s0_rlast};
    assign m0_r_src_data[1]  = {s1_rid, s1_rdata, s1_rresp, s1_rlast};
    // DECERR slave 使用 P_ID_WIDTH, 需要扩展到 P_SID_WIDTH
    assign m0_r_src_data[2]  = {{1'b0, m0_decerr_r_id}, m0_decerr_r_data, m0_decerr_r_resp, m0_decerr_r_last};

    logic [1:0] m0_r_dummy_idx;

    resp_merge #(
        .DATA_WIDTH  (R_MERGE_WIDTH),
        .NUM_SOURCES (3)
    ) u_m0_r_merge (
        .clk         (clk),
        .rst_n       (rst_n),
        .src_valid   (m0_r_src_valid),
        .src_ready   (m0_r_src_ready),
        .src_data    (m0_r_src_data),
        .dst_valid   (m0_r_merged_valid),
        .dst_ready   (m0_rready),
        .dst_data    (m0_r_merged),
        .dst_src_idx (m0_r_dummy_idx)
    );

    // DECERR R ready
    assign m0_decerr_r_ready = m0_r_src_ready[2];

    assign m0_rvalid = m0_r_merged_valid;
    // 从 slave ID 中提取原始 master ID (去掉 master 前缀位)
    // 数据打包: {slave_id[4:0], rdata[63:0], rresp[1:0], rlast}
    // slave_id[4]是前缀, slave_id[3:0]是原始ID
    assign m0_rid    = m0_r_merged[R_MERGE_WIDTH-2 -: P_ID_WIDTH];  // 提取 slave_id[3:0]
    assign m0_rdata  = m0_r_merged[P_DATA_WIDTH+2:3];
    assign m0_rresp  = m0_r_merged[2:1];
    assign m0_rlast  = m0_r_merged[0];

    // M1 R合并 (S0, S1, DECERR)
    assign m1_r_src_valid[0] = s0_r_to_m1;
    assign m1_r_src_valid[1] = s1_r_to_m1;
    assign m1_r_src_valid[2] = m1_decerr_r_valid;
    assign m1_r_src_data[0]  = {s0_rid, s0_rdata, s0_rresp, s0_rlast};
    assign m1_r_src_data[1]  = {s1_rid, s1_rdata, s1_rresp, s1_rlast};
    assign m1_r_src_data[2]  = {{1'b1, m1_decerr_r_id}, m1_decerr_r_data, m1_decerr_r_resp, m1_decerr_r_last};

    logic [1:0] m1_r_dummy_idx;

    resp_merge #(
        .DATA_WIDTH  (R_MERGE_WIDTH),
        .NUM_SOURCES (3)
    ) u_m1_r_merge (
        .clk         (clk),
        .rst_n       (rst_n),
        .src_valid   (m1_r_src_valid),
        .src_ready   (m1_r_src_ready),
        .src_data    (m1_r_src_data),
        .dst_valid   (m1_r_merged_valid),
        .dst_ready   (m1_rready),
        .dst_data    (m1_r_merged),
        .dst_src_idx (m1_r_dummy_idx)
    );

    // DECERR R ready
    assign m1_decerr_r_ready = m1_r_src_ready[2];

    assign m1_rvalid = m1_r_merged_valid;
    // 从 slave ID 中提取原始 master ID (去掉 master 前缀位)
    assign m1_rid    = m1_r_merged[R_MERGE_WIDTH-2 -: P_ID_WIDTH];  // 提取 slave_id[3:0]
    assign m1_rdata  = m1_r_merged[P_DATA_WIDTH+2:3];
    assign m1_rresp  = m1_r_merged[2:1];
    assign m1_rlast  = m1_r_merged[0];

    // S0/S1 RREADY
    assign s0_rready = (s0_r_to_m0 && m0_r_src_ready[0]) ||
                       (s0_r_to_m1 && m1_r_src_ready[0]);

    assign s1_rready = (s1_r_to_m0 && m0_r_src_ready[1]) ||
                       (s1_r_to_m1 && m1_r_src_ready[1]);

    // ========================================================================
    // B通道路由与合并
    // ========================================================================

    // 确定B返回目标
    assign s0_b_to_m0 = s0_bvalid && (s0_bid[P_SID_WIDTH-1] == 1'b0);
    assign s0_b_to_m1 = s0_bvalid && (s0_bid[P_SID_WIDTH-1] == 1'b1);
    assign s1_b_to_m0 = s1_bvalid && (s1_bid[P_SID_WIDTH-1] == 1'b0);
    assign s1_b_to_m1 = s1_bvalid && (s1_bid[P_SID_WIDTH-1] == 1'b1);

    // M0 B合并 (S0, S1, DECERR)
    assign m0_b_src_valid[0] = s0_b_to_m0;
    assign m0_b_src_valid[1] = s1_b_to_m0;
    assign m0_b_src_valid[2] = m0_decerr_b_valid;
    assign m0_b_src_data[0]  = {s0_bid, s0_bresp};
    assign m0_b_src_data[1]  = {s1_bid, s1_bresp};
    assign m0_b_src_data[2]  = {{1'b0, m0_decerr_b_id}, m0_decerr_b_resp};

    logic [1:0] m0_b_dummy_idx;

    resp_merge #(
        .DATA_WIDTH  (B_MERGE_WIDTH),
        .NUM_SOURCES (3)
    ) u_m0_b_merge (
        .clk         (clk),
        .rst_n       (rst_n),
        .src_valid   (m0_b_src_valid),
        .src_ready   (m0_b_src_ready),
        .src_data    (m0_b_src_data),
        .dst_valid   (m0_b_merged_valid),
        .dst_ready   (m0_bready),
        .dst_data    (m0_b_merged),
        .dst_src_idx (m0_b_dummy_idx)
    );

    // DECERR B ready
    assign m0_decerr_b_ready = m0_b_src_ready[2];

    assign m0_bvalid = m0_b_merged_valid;
    // 从 slave ID 中提取原始 master ID (去掉 master 前缀位)
    // 数据打包: {slave_id[4:0], bresp[1:0]}, slave_id[4]是前缀, slave_id[3:0]是原始ID
    assign m0_bid    = m0_b_merged[P_ID_WIDTH+1 : 2];  // 提取 slave_id[3:0]
    assign m0_bresp  = m0_b_merged[1:0];

    // M1 B合并 (S0, S1, DECERR)
    assign m1_b_src_valid[0] = s0_b_to_m1;
    assign m1_b_src_valid[1] = s1_b_to_m1;
    assign m1_b_src_valid[2] = m1_decerr_b_valid;
    assign m1_b_src_data[0]  = {s0_bid, s0_bresp};
    assign m1_b_src_data[1]  = {s1_bid, s1_bresp};
    assign m1_b_src_data[2]  = {{1'b1, m1_decerr_b_id}, m1_decerr_b_resp};

    logic [1:0] m1_b_dummy_idx;

    resp_merge #(
        .DATA_WIDTH  (B_MERGE_WIDTH),
        .NUM_SOURCES (3)
    ) u_m1_b_merge (
        .clk         (clk),
        .rst_n       (rst_n),
        .src_valid   (m1_b_src_valid),
        .src_ready   (m1_b_src_ready),
        .src_data    (m1_b_src_data),
        .dst_valid   (m1_b_merged_valid),
        .dst_ready   (m1_bready),
        .dst_data    (m1_b_merged),
        .dst_src_idx (m1_b_dummy_idx)
    );

    // DECERR B ready
    assign m1_decerr_b_ready = m1_b_src_ready[2];

    assign m1_bvalid = m1_b_merged_valid;
    // 从 slave ID 中提取原始 master ID (去掉 master 前缀位)
    assign m1_bid    = m1_b_merged[P_ID_WIDTH+1 : 2];  // 提取 slave_id[3:0]
    assign m1_bresp  = m1_b_merged[1:0];

    // S0/S1 BREADY
    assign s0_bready = (s0_b_to_m0 && m0_b_src_ready[0]) ||
                       (s0_b_to_m1 && m1_b_src_ready[0]);

    assign s1_bready = (s1_b_to_m0 && m0_b_src_ready[1]) ||
                       (s1_b_to_m1 && m1_b_src_ready[1]);

endmodule
