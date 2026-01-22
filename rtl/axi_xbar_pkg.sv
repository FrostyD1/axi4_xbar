// ============================================================================
// axi_xbar_pkg.sv - AXI4 Crossbar 参数与类型定义包
// Vivado 2019.1+ 兼容
// ============================================================================

package axi_xbar_pkg;

    // ========================================================================
    // 基础配置参数 (用户可修改)
    // ========================================================================
    parameter int unsigned ADDR_WIDTH       = 32;   // 地址位宽: 32/40/48/64
    parameter int unsigned DATA_WIDTH       = 64;   // 数据位宽: 32/64/128/256
    parameter int unsigned ID_WIDTH         = 4;    // Master侧ID位宽: 1-8
    parameter int unsigned USER_WIDTH       = 1;    // USER信号位宽: 0-16

    // ========================================================================
    // 拓扑配置 (本设计固定)
    // ========================================================================
    parameter int unsigned NUM_MASTERS      = 2;
    parameter int unsigned NUM_SLAVES       = 2;

    // ========================================================================
    // 派生参数 (自动计算, 勿修改)
    // ========================================================================
    parameter int unsigned STRB_WIDTH       = DATA_WIDTH / 8;
    parameter int unsigned SLAVE_ID_WIDTH   = ID_WIDTH + 1;  // +1 bit for master ID
    parameter int unsigned LEN_WIDTH        = 8;             // AXI4 固定
    parameter int unsigned SIZE_WIDTH       = 3;             // AXI4 固定
    parameter int unsigned BURST_WIDTH      = 2;
    parameter int unsigned RESP_WIDTH       = 2;
    parameter int unsigned LOCK_WIDTH       = 1;             // AXI4 (AXI3是2bit)
    parameter int unsigned CACHE_WIDTH      = 4;
    parameter int unsigned PROT_WIDTH       = 3;
    parameter int unsigned QOS_WIDTH        = 4;
    parameter int unsigned REGION_WIDTH     = 4;

    // ========================================================================
    // 地址译码配置 (Vivado 兼容: 使用独立参数)
    // ========================================================================
    // Slave 0 地址区域: 0x0000_0000 - 0x3FFF_FFFF (1GB)
    parameter logic [31:0] S0_BASE_ADDR     = 32'h0000_0000;
    parameter logic [31:0] S0_ADDR_MASK     = 32'h3FFF_FFFF;

    // Slave 1 地址区域: 0x4000_0000 - 0x7FFF_FFFF (1GB)
    parameter logic [31:0] S1_BASE_ADDR     = 32'h4000_0000;
    parameter logic [31:0] S1_ADDR_MASK     = 32'h3FFF_FFFF;

    // ========================================================================
    // FIFO/缓冲配置
    // ========================================================================
    parameter int unsigned AR_FIFO_DEPTH    = 2;
    parameter int unsigned AW_FIFO_DEPTH    = 2;
    parameter int unsigned W_FIFO_DEPTH     = 4;
    parameter int unsigned R_FIFO_DEPTH     = 4;
    parameter int unsigned B_FIFO_DEPTH     = 2;

    // ========================================================================
    // Outstanding 配置
    // ========================================================================
    parameter int unsigned MAX_RD_OUTSTANDING = 8;
    parameter int unsigned MAX_WR_OUTSTANDING = 8;

    // ========================================================================
    // 仲裁类型枚举
    // ========================================================================
    typedef enum logic [1:0] {
        ARB_ROUND_ROBIN    = 2'b00,
        ARB_FIXED_PRIORITY = 2'b01,
        ARB_WEIGHTED       = 2'b10
    } arb_type_e;

    parameter arb_type_e ARB_TYPE = ARB_ROUND_ROBIN;

    // ========================================================================
    // 功能开关
    // ========================================================================
    parameter bit ENABLE_4KB_CHECK  = 1'b1;
    parameter bit ENABLE_DECERR     = 1'b1;

    // ========================================================================
    // AXI4 Burst 类型编码
    // ========================================================================
    parameter logic [1:0] BURST_FIXED = 2'b00;
    parameter logic [1:0] BURST_INCR  = 2'b01;
    parameter logic [1:0] BURST_WRAP  = 2'b10;

    // ========================================================================
    // AXI4 响应编码
    // ========================================================================
    parameter logic [1:0] RESP_OKAY   = 2'b00;
    parameter logic [1:0] RESP_EXOKAY = 2'b01;
    parameter logic [1:0] RESP_SLVERR = 2'b10;
    parameter logic [1:0] RESP_DECERR = 2'b11;

    // ========================================================================
    // 写锁定FSM状态
    // ========================================================================
    typedef enum logic [1:0] {
        WR_IDLE      = 2'b00,
        WR_GRANTED   = 2'b01,
        WR_STREAMING = 2'b10,
        WR_COMPLETE  = 2'b11
    } wr_lock_state_e;

    // ========================================================================
    // Packed 结构体定义 (Vivado 完全支持)
    // ========================================================================

    // AXI4 地址通道打包 (AW/AR 共用) - Master侧
    typedef struct packed {
        logic [ID_WIDTH-1:0]      id;
        logic [ADDR_WIDTH-1:0]    addr;
        logic [LEN_WIDTH-1:0]     len;
        logic [SIZE_WIDTH-1:0]    size;
        logic [BURST_WIDTH-1:0]   burst;
        logic [LOCK_WIDTH-1:0]    lock;
        logic [CACHE_WIDTH-1:0]   cache;
        logic [PROT_WIDTH-1:0]    prot;
        logic [QOS_WIDTH-1:0]     qos;
        logic [REGION_WIDTH-1:0]  region;
    } axi_ax_m_t;

    // AXI4 地址通道打包 - Slave侧 (扩展ID)
    typedef struct packed {
        logic [SLAVE_ID_WIDTH-1:0] id;
        logic [ADDR_WIDTH-1:0]     addr;
        logic [LEN_WIDTH-1:0]      len;
        logic [SIZE_WIDTH-1:0]     size;
        logic [BURST_WIDTH-1:0]    burst;
        logic [LOCK_WIDTH-1:0]     lock;
        logic [CACHE_WIDTH-1:0]    cache;
        logic [PROT_WIDTH-1:0]     prot;
        logic [QOS_WIDTH-1:0]      qos;
        logic [REGION_WIDTH-1:0]   region;
    } axi_ax_s_t;

    parameter int unsigned AX_M_WIDTH = $bits(axi_ax_m_t);
    parameter int unsigned AX_S_WIDTH = $bits(axi_ax_s_t);

    // AXI4 写数据通道打包
    typedef struct packed {
        logic [DATA_WIDTH-1:0]    data;
        logic [STRB_WIDTH-1:0]    strb;
        logic                     last;
    } axi_w_t;

    parameter int unsigned W_WIDTH = $bits(axi_w_t);

    // AXI4 写响应通道打包 (Slave侧ID)
    typedef struct packed {
        logic [SLAVE_ID_WIDTH-1:0] id;
        logic [RESP_WIDTH-1:0]     resp;
    } axi_b_s_t;

    // AXI4 写响应通道打包 (Master侧ID)
    typedef struct packed {
        logic [ID_WIDTH-1:0]       id;
        logic [RESP_WIDTH-1:0]     resp;
    } axi_b_m_t;

    parameter int unsigned B_S_WIDTH = $bits(axi_b_s_t);
    parameter int unsigned B_M_WIDTH = $bits(axi_b_m_t);

    // AXI4 读数据通道打包 (Slave侧ID)
    typedef struct packed {
        logic [SLAVE_ID_WIDTH-1:0] id;
        logic [DATA_WIDTH-1:0]     data;
        logic [RESP_WIDTH-1:0]     resp;
        logic                      last;
    } axi_r_s_t;

    // AXI4 读数据通道打包 (Master侧ID)
    typedef struct packed {
        logic [ID_WIDTH-1:0]       id;
        logic [DATA_WIDTH-1:0]     data;
        logic [RESP_WIDTH-1:0]     resp;
        logic                      last;
    } axi_r_m_t;

    parameter int unsigned R_S_WIDTH = $bits(axi_r_s_t);
    parameter int unsigned R_M_WIDTH = $bits(axi_r_m_t);

endpackage
