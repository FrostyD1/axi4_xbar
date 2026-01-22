# AXI4 2×2 Crossbar 详细实施计划 (Vivado 兼容版)

## 目录
1. [参数化设计规范](#1-参数化设计规范)
2. [模块接口定义](#2-模块接口定义)
3. [Phase A: 骨架与读通道](#3-phase-a-骨架与读通道)
4. [Phase B: 写通道完整实现](#4-phase-b-写通道完整实现)
5. [Phase C: Burst全支持](#5-phase-c-burst全支持)
6. [Phase D: 乱序/保序规范化](#6-phase-d-乱序保序规范化)
7. [Phase E: 工程化与质量](#7-phase-e-工程化与质量)
8. [验证架构](#8-验证架构)
9. [时间线与里程碑](#9-时间线与里程碑)

---

## Vivado 兼容性说明

| 特性 | 支持情况 | 本项目使用方式 |
|-----|---------|---------------|
| `logic` | ✅ 完全支持 | 全部使用 logic 替代 wire/reg |
| `always_ff` / `always_comb` | ✅ 完全支持 | 推荐使用 |
| `typedef struct packed` | ✅ 完全支持 | 用于信号打包 |
| `typedef enum` | ✅ 完全支持 | 状态机、配置类型 |
| `localparam` | ✅ 完全支持 | 派生参数 |
| `generate` / `genvar` | ✅ 完全支持 | 参数化实例 |
| `interface` | ✅ 支持 | 可选使用 |
| `$clog2()` | ✅ 支持(常量) | 位宽计算 |
| unpacked 数组参数 | ⚠️ 有限支持 | **改用 packed 或展开** |
| SVA assertions | ⚠️ 仅仿真 | **条件编译包裹** |
| class / rand | ❌ 不支持 | 仅 TB 使用 |

---

## 1. 参数化设计规范

### 1.1 顶层参数表 (Vivado 兼容)

```systemverilog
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
    localparam int unsigned STRB_WIDTH      = DATA_WIDTH / 8;
    localparam int unsigned SLAVE_ID_WIDTH  = ID_WIDTH + 1;  // +1 bit for master ID
    localparam int unsigned LEN_WIDTH       = 8;             // AXI4 固定
    localparam int unsigned SIZE_WIDTH      = 3;             // AXI4 固定
    localparam int unsigned BURST_WIDTH     = 2;
    localparam int unsigned RESP_WIDTH      = 2;
    localparam int unsigned LOCK_WIDTH      = 1;             // AXI4 (AXI3是2bit)
    localparam int unsigned CACHE_WIDTH     = 4;
    localparam int unsigned PROT_WIDTH      = 3;
    localparam int unsigned QOS_WIDTH       = 4;
    localparam int unsigned REGION_WIDTH    = 4;

    // ========================================================================
    // 地址译码配置 (Vivado 兼容: 使用独立参数而非 unpacked 数组)
    // ========================================================================
    // Slave 0 地址区域
    parameter logic [ADDR_WIDTH-1:0] S0_BASE_ADDR   = 32'h0000_0000;
    parameter logic [ADDR_WIDTH-1:0] S0_ADDR_MASK   = 32'h3FFF_FFFF;  // 1GB: 0x0000_0000 - 0x3FFF_FFFF

    // Slave 1 地址区域
    parameter logic [ADDR_WIDTH-1:0] S1_BASE_ADDR   = 32'h4000_0000;
    parameter logic [ADDR_WIDTH-1:0] S1_ADDR_MASK   = 32'h3FFF_FFFF;  // 1GB: 0x4000_0000 - 0x7FFF_FFFF

    // ========================================================================
    // FIFO/缓冲配置
    // ========================================================================
    parameter int unsigned AR_FIFO_DEPTH    = 2;    // 1/2/4 (2的幂)
    parameter int unsigned AW_FIFO_DEPTH    = 2;
    parameter int unsigned W_FIFO_DEPTH     = 4;
    parameter int unsigned R_FIFO_DEPTH     = 4;
    parameter int unsigned B_FIFO_DEPTH     = 2;

    // ========================================================================
    // Outstanding 配置
    // ========================================================================
    parameter int unsigned MAX_RD_OUTSTANDING = 8;  // 1-16
    parameter int unsigned MAX_WR_OUTSTANDING = 8;

    // ========================================================================
    // 仲裁类型枚举
    // ========================================================================
    typedef enum logic [1:0] {
        ARB_ROUND_ROBIN    = 2'b00,
        ARB_FIXED_PRIORITY = 2'b01,
        ARB_WEIGHTED       = 2'b10   // 预留
    } arb_type_e;

    parameter arb_type_e ARB_TYPE = ARB_ROUND_ROBIN;

    // ========================================================================
    // 功能开关
    // ========================================================================
    parameter bit ENABLE_4KB_CHECK  = 1'b1;   // 检查4KB边界
    parameter bit ENABLE_DECERR     = 1'b1;   // 生成DECERR响应

    // ========================================================================
    // 时序优化开关 (插入寄存器切断组合路径)
    // ========================================================================
    parameter bit REG_AR_OUTPUT     = 1'b1;
    parameter bit REG_AW_OUTPUT     = 1'b1;
    parameter bit REG_W_OUTPUT      = 1'b0;   // W通道寄存器影响带宽
    parameter bit REG_R_OUTPUT      = 1'b1;
    parameter bit REG_B_OUTPUT      = 1'b1;

    // ========================================================================
    // AXI4 Burst 类型编码
    // ========================================================================
    localparam logic [1:0] BURST_FIXED = 2'b00;
    localparam logic [1:0] BURST_INCR  = 2'b01;
    localparam logic [1:0] BURST_WRAP  = 2'b10;

    // ========================================================================
    // AXI4 响应编码
    // ========================================================================
    localparam logic [1:0] RESP_OKAY   = 2'b00;
    localparam logic [1:0] RESP_EXOKAY = 2'b01;
    localparam logic [1:0] RESP_SLVERR = 2'b10;
    localparam logic [1:0] RESP_DECERR = 2'b11;

    // ========================================================================
    // Packed 结构体定义 (Vivado 完全支持)
    // ========================================================================

    // AXI4 地址通道打包 (AW/AR 共用)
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
    } axi_ax_t;

    localparam int unsigned AX_WIDTH = $bits(axi_ax_t);

    // AXI4 写数据通道打包
    typedef struct packed {
        logic [DATA_WIDTH-1:0]    data;
        logic [STRB_WIDTH-1:0]    strb;
        logic                     last;
    } axi_w_t;

    localparam int unsigned W_PAYLOAD_WIDTH = $bits(axi_w_t);

    // AXI4 写响应通道打包 (Slave侧ID)
    typedef struct packed {
        logic [SLAVE_ID_WIDTH-1:0] id;
        logic [RESP_WIDTH-1:0]     resp;
    } axi_b_t;

    localparam int unsigned B_WIDTH = $bits(axi_b_t);

    // AXI4 读数据通道打包 (Slave侧ID)
    typedef struct packed {
        logic [SLAVE_ID_WIDTH-1:0] id;
        logic [DATA_WIDTH-1:0]     data;
        logic [RESP_WIDTH-1:0]     resp;
        logic                      last;
    } axi_r_t;

    localparam int unsigned R_WIDTH = $bits(axi_r_t);

    // ========================================================================
    // 内部路由信息
    // ========================================================================
    typedef struct packed {
        logic                     dst_slave;    // 目标Slave (0/1)
        logic                     src_master;   // 源Master (0/1)
        logic [ID_WIDTH-1:0]      orig_id;      // 原始ID
        logic                     decode_err;   // 地址译码错误
    } route_info_t;

    // ========================================================================
    // 写锁定FSM状态
    // ========================================================================
    typedef enum logic [1:0] {
        WR_IDLE      = 2'b00,   // 空闲
        WR_GRANTED   = 2'b01,   // AW已授权, 等待W
        WR_STREAMING = 2'b10,   // W传输中
        WR_COMPLETE  = 2'b11    // 等待解锁
    } wr_lock_state_e;

    // ========================================================================
    // 函数: 计算对齐地址
    // ========================================================================
    function automatic logic [ADDR_WIDTH-1:0] align_addr(
        input logic [ADDR_WIDTH-1:0] addr,
        input logic [SIZE_WIDTH-1:0] size
    );
        logic [ADDR_WIDTH-1:0] mask;
        mask = (1 << size) - 1;
        return addr & ~mask;
    endfunction

    // ========================================================================
    // 函数: 地址译码
    // ========================================================================
    function automatic logic decode_to_slave0(
        input logic [ADDR_WIDTH-1:0] addr
    );
        return ((addr & ~S0_ADDR_MASK) == S0_BASE_ADDR);
    endfunction

    function automatic logic decode_to_slave1(
        input logic [ADDR_WIDTH-1:0] addr
    );
        return ((addr & ~S1_ADDR_MASK) == S1_BASE_ADDR);
    endfunction

endpackage
```

### 1.2 参数合法性检查 (仿真时执行)

```systemverilog
// ============================================================================
// axi_xbar_param_check.sv - 参数检查模块 (仅仿真, 综合时排除)
// ============================================================================

`ifndef SYNTHESIS
module axi_xbar_param_check
    import axi_xbar_pkg::*;
();
    initial begin
        // 数据宽度检查
        if (!(DATA_WIDTH inside {32, 64, 128, 256})) begin
            $fatal(1, "ERROR: DATA_WIDTH=%0d invalid, must be 32/64/128/256", DATA_WIDTH);
        end

        // 地址宽度检查
        if (!(ADDR_WIDTH inside {32, 40, 48, 64})) begin
            $fatal(1, "ERROR: ADDR_WIDTH=%0d invalid, must be 32/40/48/64", ADDR_WIDTH);
        end

        // ID宽度检查
        if (ID_WIDTH < 1 || ID_WIDTH > 8) begin
            $fatal(1, "ERROR: ID_WIDTH=%0d invalid, must be 1-8", ID_WIDTH);
        end

        // FIFO深度检查 (必须是2的幂)
        if ((AR_FIFO_DEPTH & (AR_FIFO_DEPTH - 1)) != 0) begin
            $fatal(1, "ERROR: AR_FIFO_DEPTH=%0d must be power of 2", AR_FIFO_DEPTH);
        end

        // 地址区域不重叠检查
        if (decode_to_slave0(S1_BASE_ADDR)) begin
            $fatal(1, "ERROR: S0 and S1 address regions overlap");
        end

        $display("Parameter check PASSED");
        $display("  ADDR_WIDTH      = %0d", ADDR_WIDTH);
        $display("  DATA_WIDTH      = %0d", DATA_WIDTH);
        $display("  ID_WIDTH        = %0d", ID_WIDTH);
        $display("  SLAVE_ID_WIDTH  = %0d", SLAVE_ID_WIDTH);
        $display("  S0 region: 0x%08h - 0x%08h", S0_BASE_ADDR, S0_BASE_ADDR | S0_ADDR_MASK);
        $display("  S1 region: 0x%08h - 0x%08h", S1_BASE_ADDR, S1_BASE_ADDR | S1_ADDR_MASK);
    end
endmodule
`endif
```

---

## 2. 模块接口定义

### 2.1 顶层模块接口

```systemverilog
// ============================================================================
// axi_xbar_2x2.sv - AXI4 2x2 Crossbar 顶层模块
// ============================================================================

module axi_xbar_2x2
    import axi_xbar_pkg::*;
#(
    // 可在实例化时覆盖的参数
    parameter int unsigned P_ADDR_WIDTH = ADDR_WIDTH,
    parameter int unsigned P_DATA_WIDTH = DATA_WIDTH,
    parameter int unsigned P_ID_WIDTH   = ID_WIDTH
)(
    input  logic                            clk,
    input  logic                            rst_n,

    // ========================================================================
    // Master 0 Interface
    // ========================================================================
    // AW Channel
    input  logic                            m0_awvalid,
    output logic                            m0_awready,
    input  logic [P_ID_WIDTH-1:0]           m0_awid,
    input  logic [P_ADDR_WIDTH-1:0]         m0_awaddr,
    input  logic [7:0]                      m0_awlen,
    input  logic [2:0]                      m0_awsize,
    input  logic [1:0]                      m0_awburst,
    input  logic                            m0_awlock,
    input  logic [3:0]                      m0_awcache,
    input  logic [2:0]                      m0_awprot,
    input  logic [3:0]                      m0_awqos,
    input  logic [3:0]                      m0_awregion,

    // W Channel
    input  logic                            m0_wvalid,
    output logic                            m0_wready,
    input  logic [P_DATA_WIDTH-1:0]         m0_wdata,
    input  logic [P_DATA_WIDTH/8-1:0]       m0_wstrb,
    input  logic                            m0_wlast,

    // B Channel
    output logic                            m0_bvalid,
    input  logic                            m0_bready,
    output logic [P_ID_WIDTH-1:0]           m0_bid,
    output logic [1:0]                      m0_bresp,

    // AR Channel
    input  logic                            m0_arvalid,
    output logic                            m0_arready,
    input  logic [P_ID_WIDTH-1:0]           m0_arid,
    input  logic [P_ADDR_WIDTH-1:0]         m0_araddr,
    input  logic [7:0]                      m0_arlen,
    input  logic [2:0]                      m0_arsize,
    input  logic [1:0]                      m0_arburst,
    input  logic                            m0_arlock,
    input  logic [3:0]                      m0_arcache,
    input  logic [2:0]                      m0_arprot,
    input  logic [3:0]                      m0_arqos,
    input  logic [3:0]                      m0_arregion,

    // R Channel
    output logic                            m0_rvalid,
    input  logic                            m0_rready,
    output logic [P_ID_WIDTH-1:0]           m0_rid,
    output logic [P_DATA_WIDTH-1:0]         m0_rdata,
    output logic [1:0]                      m0_rresp,
    output logic                            m0_rlast,

    // ========================================================================
    // Master 1 Interface (与M0结构相同)
    // ========================================================================
    input  logic                            m1_awvalid,
    output logic                            m1_awready,
    input  logic [P_ID_WIDTH-1:0]           m1_awid,
    input  logic [P_ADDR_WIDTH-1:0]         m1_awaddr,
    input  logic [7:0]                      m1_awlen,
    input  logic [2:0]                      m1_awsize,
    input  logic [1:0]                      m1_awburst,
    input  logic                            m1_awlock,
    input  logic [3:0]                      m1_awcache,
    input  logic [2:0]                      m1_awprot,
    input  logic [3:0]                      m1_awqos,
    input  logic [3:0]                      m1_awregion,

    input  logic                            m1_wvalid,
    output logic                            m1_wready,
    input  logic [P_DATA_WIDTH-1:0]         m1_wdata,
    input  logic [P_DATA_WIDTH/8-1:0]       m1_wstrb,
    input  logic                            m1_wlast,

    output logic                            m1_bvalid,
    input  logic                            m1_bready,
    output logic [P_ID_WIDTH-1:0]           m1_bid,
    output logic [1:0]                      m1_bresp,

    input  logic                            m1_arvalid,
    output logic                            m1_arready,
    input  logic [P_ID_WIDTH-1:0]           m1_arid,
    input  logic [P_ADDR_WIDTH-1:0]         m1_araddr,
    input  logic [7:0]                      m1_arlen,
    input  logic [2:0]                      m1_arsize,
    input  logic [1:0]                      m1_arburst,
    input  logic                            m1_arlock,
    input  logic [3:0]                      m1_arcache,
    input  logic [2:0]                      m1_arprot,
    input  logic [3:0]                      m1_arqos,
    input  logic [3:0]                      m1_arregion,

    output logic                            m1_rvalid,
    input  logic                            m1_rready,
    output logic [P_ID_WIDTH-1:0]           m1_rid,
    output logic [P_DATA_WIDTH-1:0]         m1_rdata,
    output logic [1:0]                      m1_rresp,
    output logic                            m1_rlast,

    // ========================================================================
    // Slave 0 Interface (ID 宽度扩展)
    // ========================================================================
    output logic                            s0_awvalid,
    input  logic                            s0_awready,
    output logic [P_ID_WIDTH:0]             s0_awid,      // 扩展1bit
    output logic [P_ADDR_WIDTH-1:0]         s0_awaddr,
    output logic [7:0]                      s0_awlen,
    output logic [2:0]                      s0_awsize,
    output logic [1:0]                      s0_awburst,
    output logic                            s0_awlock,
    output logic [3:0]                      s0_awcache,
    output logic [2:0]                      s0_awprot,
    output logic [3:0]                      s0_awqos,
    output logic [3:0]                      s0_awregion,

    output logic                            s0_wvalid,
    input  logic                            s0_wready,
    output logic [P_DATA_WIDTH-1:0]         s0_wdata,
    output logic [P_DATA_WIDTH/8-1:0]       s0_wstrb,
    output logic                            s0_wlast,

    input  logic                            s0_bvalid,
    output logic                            s0_bready,
    input  logic [P_ID_WIDTH:0]             s0_bid,
    input  logic [1:0]                      s0_bresp,

    output logic                            s0_arvalid,
    input  logic                            s0_arready,
    output logic [P_ID_WIDTH:0]             s0_arid,
    output logic [P_ADDR_WIDTH-1:0]         s0_araddr,
    output logic [7:0]                      s0_arlen,
    output logic [2:0]                      s0_arsize,
    output logic [1:0]                      s0_arburst,
    output logic                            s0_arlock,
    output logic [3:0]                      s0_arcache,
    output logic [2:0]                      s0_arprot,
    output logic [3:0]                      s0_arqos,
    output logic [3:0]                      s0_arregion,

    input  logic                            s0_rvalid,
    output logic                            s0_rready,
    input  logic [P_ID_WIDTH:0]             s0_rid,
    input  logic [P_DATA_WIDTH-1:0]         s0_rdata,
    input  logic [1:0]                      s0_rresp,
    input  logic                            s0_rlast,

    // ========================================================================
    // Slave 1 Interface (与S0结构相同)
    // ========================================================================
    output logic                            s1_awvalid,
    input  logic                            s1_awready,
    output logic [P_ID_WIDTH:0]             s1_awid,
    output logic [P_ADDR_WIDTH-1:0]         s1_awaddr,
    output logic [7:0]                      s1_awlen,
    output logic [2:0]                      s1_awsize,
    output logic [1:0]                      s1_awburst,
    output logic                            s1_awlock,
    output logic [3:0]                      s1_awcache,
    output logic [2:0]                      s1_awprot,
    output logic [3:0]                      s1_awqos,
    output logic [3:0]                      s1_awregion,

    output logic                            s1_wvalid,
    input  logic                            s1_wready,
    output logic [P_DATA_WIDTH-1:0]         s1_wdata,
    output logic [P_DATA_WIDTH/8-1:0]       s1_wstrb,
    output logic                            s1_wlast,

    input  logic                            s1_bvalid,
    output logic                            s1_bready,
    input  logic [P_ID_WIDTH:0]             s1_bid,
    input  logic [1:0]                      s1_bresp,

    output logic                            s1_arvalid,
    input  logic                            s1_arready,
    output logic [P_ID_WIDTH:0]             s1_arid,
    output logic [P_ADDR_WIDTH-1:0]         s1_araddr,
    output logic [7:0]                      s1_arlen,
    output logic [2:0]                      s1_arsize,
    output logic [1:0]                      s1_arburst,
    output logic                            s1_arlock,
    output logic [3:0]                      s1_arcache,
    output logic [2:0]                      s1_arprot,
    output logic [3:0]                      s1_arqos,
    output logic [3:0]                      s1_arregion,

    input  logic                            s1_rvalid,
    output logic                            s1_rready,
    input  logic [P_ID_WIDTH:0]             s1_rid,
    input  logic [P_DATA_WIDTH-1:0]         s1_rdata,
    input  logic [1:0]                      s1_rresp,
    input  logic                            s1_rlast
);

    // 内部信号与子模块实例化 (见后续章节)

endmodule
```

### 2.2 子模块接口规范

#### 2.2.1 地址译码模块

```systemverilog
// ============================================================================
// addr_decode.sv - 地址译码模块
// ============================================================================

module addr_decode
    import axi_xbar_pkg::*;
#(
    parameter int unsigned P_ADDR_WIDTH = ADDR_WIDTH
)(
    input  logic [P_ADDR_WIDTH-1:0]     addr,
    output logic                        sel_s0,       // 选中Slave0
    output logic                        sel_s1,       // 选中Slave1
    output logic                        decode_err    // 地址无效
);

    // 地址匹配逻辑
    always_comb begin
        sel_s0 = ((addr & ~S0_ADDR_MASK) == S0_BASE_ADDR);
        sel_s1 = ((addr & ~S1_ADDR_MASK) == S1_BASE_ADDR);

        // 无匹配则decode error
        decode_err = ~(sel_s0 | sel_s1);
    end

endmodule
```

#### 2.2.2 Round-Robin 仲裁器

```systemverilog
// ============================================================================
// arbiter_rr.sv - 参数化 Round-Robin 仲裁器
// ============================================================================

module arbiter_rr #(
    parameter int unsigned NUM_REQ      = 2,          // 请求者数量
    parameter bit          LOCK_ENABLE  = 1'b0        // 是否支持锁定
)(
    input  logic                        clk,
    input  logic                        rst_n,

    // 请求与授权
    input  logic [NUM_REQ-1:0]          req,          // 请求信号
    output logic [NUM_REQ-1:0]          grant,        // 独热授权
    output logic                        grant_valid,  // 有授权输出

    // 锁定控制 (LOCK_ENABLE=1时有效)
    input  logic                        lock_req,     // 请求锁定
    input  logic                        unlock        // 解锁信号
);

    // 上一次授权位置 (用于轮询)
    logic [NUM_REQ-1:0] last_grant_q;
    logic [NUM_REQ-1:0] last_grant_d;

    // 锁定状态
    logic locked_q;
    logic [NUM_REQ-1:0] locked_grant_q;

    // 双倍请求用于环形查找
    logic [2*NUM_REQ-1:0] double_req;
    logic [2*NUM_REQ-1:0] double_grant;
    logic [NUM_REQ-1:0]   next_grant;

    assign double_req = {req, req};

    // Round-Robin 逻辑: 从 last_grant 下一位开始找第一个请求
    always_comb begin
        double_grant = double_req & ~(double_req - {last_grant_q, last_grant_q});
        next_grant   = double_grant[NUM_REQ-1:0] | double_grant[2*NUM_REQ-1:NUM_REQ];
    end

    // 输出授权
    always_comb begin
        if (LOCK_ENABLE && locked_q) begin
            // 锁定模式: 保持之前的授权
            grant       = locked_grant_q & req;  // 被锁定者必须仍有请求
            grant_valid = |grant;
        end else begin
            grant       = next_grant;
            grant_valid = |req;
        end
    end

    // 更新 last_grant
    always_comb begin
        if (grant_valid && !locked_q) begin
            last_grant_d = grant;
        end else begin
            last_grant_d = last_grant_q;
        end
    end

    // 寄存器
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            last_grant_q   <= {{(NUM_REQ-1){1'b0}}, 1'b1};  // 初始指向0
            locked_q       <= 1'b0;
            locked_grant_q <= '0;
        end else begin
            last_grant_q <= last_grant_d;

            if (LOCK_ENABLE) begin
                if (unlock) begin
                    locked_q <= 1'b0;
                end else if (lock_req && grant_valid && !locked_q) begin
                    locked_q       <= 1'b1;
                    locked_grant_q <= grant;
                end
            end
        end
    end

endmodule
```

#### 2.2.3 写锁定 FSM

```systemverilog
// ============================================================================
// write_lock_fsm.sv - 写通道锁定状态机 (每Slave一个)
// ============================================================================

module write_lock_fsm
    import axi_xbar_pkg::*;
(
    input  logic            clk,
    input  logic            rst_n,

    // AW 仲裁结果
    input  logic            aw_grant_valid,   // 本周期有AW授权
    input  logic            aw_winner,        // 获胜者: 0=M0, 1=M1

    // W 通道握手
    input  logic            w_valid,
    input  logic            w_ready,
    input  logic            w_last,

    // 输出
    output logic            w_locked,         // 当前是否锁定
    output logic            w_owner,          // 锁定归属: 0=M0, 1=M1
    output logic            aw_block,         // 阻塞新AW请求
    output wr_lock_state_e  state_out         // 状态输出 (调试用)
);

    wr_lock_state_e state_q, state_d;
    logic           owner_q, owner_d;

    // 状态转移
    always_comb begin
        state_d = state_q;
        owner_d = owner_q;

        case (state_q)
            WR_IDLE: begin
                if (aw_grant_valid) begin
                    state_d = WR_GRANTED;
                    owner_d = aw_winner;
                end
            end

            WR_GRANTED: begin
                // 等待第一个W beat
                if (w_valid && w_ready) begin
                    if (w_last) begin
                        // 单beat burst, 直接完成
                        state_d = WR_COMPLETE;
                    end else begin
                        state_d = WR_STREAMING;
                    end
                end
            end

            WR_STREAMING: begin
                // 等待WLAST
                if (w_valid && w_ready && w_last) begin
                    state_d = WR_COMPLETE;
                end
            end

            WR_COMPLETE: begin
                // 下一拍回到IDLE (可立即接受新AW)
                state_d = WR_IDLE;
            end

            default: state_d = WR_IDLE;
        endcase
    end

    // 输出
    assign w_locked  = (state_q != WR_IDLE);
    assign w_owner   = owner_q;
    assign aw_block  = (state_q != WR_IDLE) && (state_q != WR_COMPLETE);
    assign state_out = state_q;

    // 寄存器
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_q <= WR_IDLE;
            owner_q <= 1'b0;
        end else begin
            state_q <= state_d;
            owner_q <= owner_d;
        end
    end

endmodule
```

#### 2.2.4 ID 改写模块

```systemverilog
// ============================================================================
// id_remap.sv - ID 改写与还原
// ============================================================================

module id_remap #(
    parameter int unsigned ID_WIDTH_IN  = 4,
    parameter int unsigned ID_WIDTH_OUT = 5    // = ID_WIDTH_IN + 1
)(
    // 发送方向: Master -> Slave (扩展ID)
    input  logic                        master_id,    // 0 or 1
    input  logic [ID_WIDTH_IN-1:0]      id_in,
    output logic [ID_WIDTH_OUT-1:0]     id_out,

    // 返回方向: Slave -> Master (还原ID)
    input  logic [ID_WIDTH_OUT-1:0]     id_return,
    output logic [ID_WIDTH_IN-1:0]      id_orig,
    output logic                        src_master    // 提取的Master编号
);

    // 发送: OUT_ID = {master_id, orig_id}
    assign id_out = {master_id, id_in};

    // 返回: 解析
    assign src_master = id_return[ID_WIDTH_OUT-1];
    assign id_orig    = id_return[ID_WIDTH_IN-1:0];

endmodule
```

#### 2.2.5 Skid Buffer

```systemverilog
// ============================================================================
// skid_buffer.sv - Skid Buffer (切断ready组合路径)
// ============================================================================

module skid_buffer #(
    parameter int unsigned DATA_WIDTH = 64
)(
    input  logic                    clk,
    input  logic                    rst_n,

    // 输入侧
    input  logic                    in_valid,
    output logic                    in_ready,
    input  logic [DATA_WIDTH-1:0]   in_data,

    // 输出侧
    output logic                    out_valid,
    input  logic                    out_ready,
    output logic [DATA_WIDTH-1:0]   out_data
);

    // Skid寄存器
    logic                   skid_valid_q;
    logic [DATA_WIDTH-1:0]  skid_data_q;

    // 输出选择
    assign out_valid = in_valid | skid_valid_q;
    assign out_data  = skid_valid_q ? skid_data_q : in_data;

    // 输入ready: 当skid为空时可接收
    assign in_ready  = ~skid_valid_q;

    // Skid寄存器更新
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            skid_valid_q <= 1'b0;
            skid_data_q  <= '0;
        end else begin
            if (skid_valid_q) begin
                // Skid中有数据, 等待输出握手
                if (out_ready) begin
                    skid_valid_q <= 1'b0;
                end
            end else begin
                // Skid为空
                if (in_valid && !out_ready) begin
                    // 输入有效但输出阻塞, 存入skid
                    skid_valid_q <= 1'b1;
                    skid_data_q  <= in_data;
                end
            end
        end
    end

endmodule
```

#### 2.2.6 同步 FIFO

```systemverilog
// ============================================================================
// fifo_sync.sv - 参数化同步FIFO
// ============================================================================

module fifo_sync #(
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned DEPTH      = 4      // 必须是2的幂
)(
    input  logic                    clk,
    input  logic                    rst_n,

    // 写端口
    input  logic                    wr_en,
    input  logic [DATA_WIDTH-1:0]   wr_data,
    output logic                    full,

    // 读端口
    input  logic                    rd_en,
    output logic [DATA_WIDTH-1:0]   rd_data,
    output logic                    empty,

    // 状态
    output logic [$clog2(DEPTH):0]  level       // 当前数据量
);

    localparam int unsigned ADDR_WIDTH = $clog2(DEPTH);

    // 存储
    logic [DATA_WIDTH-1:0] mem [DEPTH];

    // 指针
    logic [ADDR_WIDTH:0] wr_ptr_q, rd_ptr_q;
    logic [ADDR_WIDTH:0] wr_ptr_d, rd_ptr_d;

    // 地址 (低位)
    logic [ADDR_WIDTH-1:0] wr_addr, rd_addr;
    assign wr_addr = wr_ptr_q[ADDR_WIDTH-1:0];
    assign rd_addr = rd_ptr_q[ADDR_WIDTH-1:0];

    // 空满判断
    assign empty = (wr_ptr_q == rd_ptr_q);
    assign full  = (wr_ptr_q[ADDR_WIDTH] != rd_ptr_q[ADDR_WIDTH]) &&
                   (wr_ptr_q[ADDR_WIDTH-1:0] == rd_ptr_q[ADDR_WIDTH-1:0]);

    // 数据量
    assign level = wr_ptr_q - rd_ptr_q;

    // 读数据
    assign rd_data = mem[rd_addr];

    // 指针更新
    always_comb begin
        wr_ptr_d = wr_ptr_q;
        rd_ptr_d = rd_ptr_q;

        if (wr_en && !full) begin
            wr_ptr_d = wr_ptr_q + 1'b1;
        end

        if (rd_en && !empty) begin
            rd_ptr_d = rd_ptr_q + 1'b1;
        end
    end

    // 寄存器
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr_q <= '0;
            rd_ptr_q <= '0;
        end else begin
            wr_ptr_q <= wr_ptr_d;
            rd_ptr_q <= rd_ptr_d;
        end
    end

    // 写存储
    always_ff @(posedge clk) begin
        if (wr_en && !full) begin
            mem[wr_addr] <= wr_data;
        end
    end

endmodule
```

#### 2.2.7 响应合并模块

```systemverilog
// ============================================================================
// resp_merge.sv - 响应合并仲裁 (R/B通道, 多源合并到单Master)
// ============================================================================

module resp_merge #(
    parameter int unsigned DATA_WIDTH  = 64,
    parameter int unsigned NUM_SOURCES = 2,
    parameter int unsigned FIFO_DEPTH  = 2
)(
    input  logic                        clk,
    input  logic                        rst_n,

    // 多个输入源 (来自不同Slave)
    input  logic [NUM_SOURCES-1:0]      src_valid,
    output logic [NUM_SOURCES-1:0]      src_ready,
    input  logic [DATA_WIDTH-1:0]       src_data [NUM_SOURCES],

    // 单个输出 (到Master)
    output logic                        dst_valid,
    input  logic                        dst_ready,
    output logic [DATA_WIDTH-1:0]       dst_data
);

    // 仲裁授权
    logic [NUM_SOURCES-1:0] grant;
    logic                   grant_valid;

    // 仲裁器实例
    arbiter_rr #(
        .NUM_REQ     (NUM_SOURCES),
        .LOCK_ENABLE (1'b0)
    ) u_arb (
        .clk         (clk),
        .rst_n       (rst_n),
        .req         (src_valid),
        .grant       (grant),
        .grant_valid (grant_valid),
        .lock_req    (1'b0),
        .unlock      (1'b1)
    );

    // 输出选择
    always_comb begin
        dst_valid = grant_valid;
        dst_data  = '0;
        src_ready = '0;

        for (int i = 0; i < NUM_SOURCES; i++) begin
            if (grant[i]) begin
                dst_data     = src_data[i];
                src_ready[i] = dst_ready;
            end
        end
    end

endmodule
```

---

## 3. Phase A: 骨架与读通道

### 3.1 目标与范围

| 项目 | 内容 |
|-----|------|
| **目标** | 建立2×2拓扑骨架, AR/R通道完整跑通 |
| **限制** | 暂只支持单beat (LEN=0), 固定SIZE |
| **预计工时** | 1.5-2周 |

### 3.2 详细任务分解

```
Week 1: 框架与基础模块
├── Day 1-2: Package 与参数
│   ├── [  ] axi_xbar_pkg.sv 完成
│   ├── [  ] axi_xbar_param_check.sv (仿真用)
│   └── [  ] 创建 Vivado 工程, 添加文件
│
├── Day 3: 地址译码
│   ├── [  ] addr_decode.sv 实现
│   ├── [  ] 单元测试 (仿真验证地址映射)
│   └── [  ] 边界地址测试
│
├── Day 4: ID改写
│   ├── [  ] id_remap.sv 实现
│   └── [  ] 单元测试
│
└── Day 5: 仲裁器
    ├── [  ] arbiter_rr.sv 实现
    ├── [  ] Round-robin 行为验证
    └── [  ] 锁定模式验证 (为Phase B准备)

Week 2: AR/R通道与集成
├── Day 1-2: AR通道
│   ├── [  ] M0/M1 AR -> decode -> S0/S1 路由
│   ├── [  ] per-Slave AR仲裁
│   ├── [  ] AR ID改写
│   ├── [  ] ARREADY 生成逻辑
│   └── [  ] Skid buffer 插入 (可选)
│
├── Day 3-4: R通道
│   ├── [  ] R返回路由 (RID MSB -> Master选择)
│   ├── [  ] resp_merge 实现
│   ├── [  ] R ID还原
│   ├── [  ] RLAST透传
│   └── [  ] RREADY fanout
│
└── Day 5: 集成测试
    ├── [  ] 顶层 axi_xbar_2x2.sv 连线
    ├── [  ] Directed test: M0->S0, M1->S1
    ├── [  ] Directed test: M0/M1 竞争读S0
    └── [  ] Vivado 综合检查 (无Error)
```

### 3.3 AR/R 通道核心逻辑

```systemverilog
// ============================================================================
// AR通道路由逻辑 (在顶层模块内)
// ============================================================================

// ---------- 地址译码 ----------
logic m0_ar_sel_s0, m0_ar_sel_s1, m0_ar_decode_err;
logic m1_ar_sel_s0, m1_ar_sel_s1, m1_ar_decode_err;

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

// ---------- Slave 0 AR仲裁 ----------
logic [1:0] s0_ar_req;
logic [1:0] s0_ar_grant;
logic       s0_ar_grant_valid;

assign s0_ar_req[0] = m0_arvalid && m0_ar_sel_s0;
assign s0_ar_req[1] = m1_arvalid && m1_ar_sel_s0;

arbiter_rr #(.NUM_REQ(2)) u_s0_ar_arb (
    .clk         (clk),
    .rst_n       (rst_n),
    .req         (s0_ar_req),
    .grant       (s0_ar_grant),
    .grant_valid (s0_ar_grant_valid),
    .lock_req    (1'b0),
    .unlock      (1'b1)
);

// ---------- S0 AR输出选择 ----------
always_comb begin
    if (s0_ar_grant[0]) begin
        // M0 获胜
        s0_arvalid  = m0_arvalid && m0_ar_sel_s0;
        s0_arid     = {1'b0, m0_arid};  // ID扩展: {master_id, orig_id}
        s0_araddr   = m0_araddr;
        s0_arlen    = m0_arlen;
        s0_arsize   = m0_arsize;
        s0_arburst  = m0_arburst;
        s0_arlock   = m0_arlock;
        s0_arcache  = m0_arcache;
        s0_arprot   = m0_arprot;
        s0_arqos    = m0_arqos;
        s0_arregion = m0_arregion;
    end else begin
        // M1 获胜 (或无请求)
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
    end
end

// ---------- ARREADY 反馈 ----------
// M0_ARREADY: 当M0请求的目标Slave ready且M0获得授权时
assign m0_arready = (m0_ar_sel_s0 && s0_ar_grant[0] && s0_arready) ||
                    (m0_ar_sel_s1 && s1_ar_grant[0] && s1_arready) ||
                    (m0_ar_decode_err);  // decode error时也要握手

assign m1_arready = (m1_ar_sel_s0 && s0_ar_grant[1] && s0_arready) ||
                    (m1_ar_sel_s1 && s1_ar_grant[1] && s1_arready) ||
                    (m1_ar_decode_err);

// ============================================================================
// R通道路由逻辑
// ============================================================================

// ---------- R返回解析 ----------
logic s0_r_to_m0, s0_r_to_m1;
logic s1_r_to_m0, s1_r_to_m1;

assign s0_r_to_m0 = s0_rvalid && (s0_rid[P_ID_WIDTH] == 1'b0);
assign s0_r_to_m1 = s0_rvalid && (s0_rid[P_ID_WIDTH] == 1'b1);
assign s1_r_to_m0 = s1_rvalid && (s1_rid[P_ID_WIDTH] == 1'b0);
assign s1_r_to_m1 = s1_rvalid && (s1_rid[P_ID_WIDTH] == 1'b1);

// ---------- M0 R合并 ----------
logic [1:0] m0_r_src_valid;
logic [1:0] m0_r_src_ready;
logic [R_WIDTH-1:0] m0_r_src_data [2];

assign m0_r_src_valid[0] = s0_r_to_m0;
assign m0_r_src_valid[1] = s1_r_to_m0;
assign m0_r_src_data[0]  = {s0_rid, s0_rdata, s0_rresp, s0_rlast};
assign m0_r_src_data[1]  = {s1_rid, s1_rdata, s1_rresp, s1_rlast};

logic [R_WIDTH-1:0] m0_r_merged;

resp_merge #(
    .DATA_WIDTH  (R_WIDTH),
    .NUM_SOURCES (2)
) u_m0_r_merge (
    .clk       (clk),
    .rst_n     (rst_n),
    .src_valid (m0_r_src_valid),
    .src_ready (m0_r_src_ready),
    .src_data  (m0_r_src_data),
    .dst_valid (m0_rvalid),
    .dst_ready (m0_rready),
    .dst_data  (m0_r_merged)
);

// ID还原
assign m0_rid   = m0_r_merged[R_WIDTH-1 -: P_ID_WIDTH];  // 去掉MSB
assign m0_rdata = m0_r_merged[DATA_WIDTH+RESP_WIDTH+1-1 : RESP_WIDTH+1];
assign m0_rresp = m0_r_merged[RESP_WIDTH : 1];
assign m0_rlast = m0_r_merged[0];

// ---------- RREADY fanout ----------
// S0_RREADY: 当S0返回给M0且M0 ready, 或返回给M1且M1 ready
assign s0_rready = (s0_r_to_m0 && m0_r_src_ready[0]) ||
                   (s0_r_to_m1 && m1_r_src_ready[0]);

assign s1_rready = (s1_r_to_m0 && m0_r_src_ready[1]) ||
                   (s1_r_to_m1 && m1_r_src_ready[1]);
```

### 3.4 Phase A 退出标准

| 检查项 | 标准 |
|-------|------|
| 基本路由 | M0→S0, M1→S1 单读 PASS |
| 竞争仲裁 | M0/M1 同时读S0, 轮流获胜 |
| R合并 | S0/S1 同时返回给M0, 无丢失 |
| Vivado综合 | 0 Error, 0 Critical Warning |
| 代码覆盖 | Line Coverage > 80% |

---

## 4. Phase B: 写通道完整实现

### 4.1 目标与范围

| 项目 | 内容 |
|-----|------|
| **目标** | AW/W/B全通, 写锁定机制正确 |
| **关键难点** | W通道无ID, 必须lock until WLAST |
| **预计工时** | 2-2.5周 |

### 4.2 详细任务分解

```
Week 1: AW/W通道
├── Day 1-2: 写锁定FSM
│   ├── [  ] write_lock_fsm.sv 完成
│   ├── [  ] 状态转移验证
│   └── [  ] 边界情况 (单beat burst)
│
├── Day 3-4: AW仲裁与路由
│   ├── [  ] per-Slave AW仲裁 (带锁定)
│   ├── [  ] AW路由矩阵
│   ├── [  ] AWID 改写
│   ├── [  ] AWREADY 生成 (锁定时阻塞)
│   └── [  ] 集成到顶层
│
└── Day 5: W通道路由
    ├── [  ] W数据根据 w_owner 路由
    ├── [  ] 非owner的 WREADY = 0
    ├── [  ] WLAST 透传与监测
    └── [  ] 集成测试

Week 2: B通道与读写混合
├── Day 1-2: B通道
│   ├── [  ] B返回路由 (BID MSB)
│   ├── [  ] resp_merge_b 实现 (可复用resp_merge)
│   ├── [  ] BID 还原
│   └── [  ] BREADY fanout
│
├── Day 3-4: 写通道集成测试
│   ├── [  ] 单Master单Slave写
│   ├── [  ] 双Master竞争写同一Slave
│   ├── [  ] 验证锁定期间loser被阻塞
│   ├── [  ] Burst写 (多beat W)
│   └── [  ] WLAST后解锁验证
│
└── Day 5: 读写混合验证
    ├── [  ] 同一Master读写并行
    ├── [  ] 不同Master读写交叉
    ├── [  ] Vivado综合检查
    └── [  ] 回归测试固化
```

### 4.3 写通道核心逻辑

```systemverilog
// ============================================================================
// AW/W通道路由逻辑 (在顶层模块内)
// ============================================================================

// ---------- 地址译码 (与AR类似) ----------
logic m0_aw_sel_s0, m0_aw_sel_s1, m0_aw_decode_err;
logic m1_aw_sel_s0, m1_aw_sel_s1, m1_aw_decode_err;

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

// ---------- Slave 0 写锁定FSM ----------
logic       s0_w_locked;
logic       s0_w_owner;
logic       s0_aw_block;

// 当前活跃的W是否握手
logic s0_w_handshake;
assign s0_w_handshake = s0_wvalid && s0_wready;

// 实际发给S0的W
logic s0_w_active_last;
assign s0_w_active_last = s0_w_handshake && s0_wlast;

write_lock_fsm u_s0_wr_fsm (
    .clk            (clk),
    .rst_n          (rst_n),
    .aw_grant_valid (s0_aw_grant_valid && s0_awready),  // AW实际握手
    .aw_winner      (s0_aw_grant[1]),                   // 0=M0, 1=M1
    .w_valid        (s0_wvalid),
    .w_ready        (s0_wready),
    .w_last         (s0_wlast),
    .w_locked       (s0_w_locked),
    .w_owner        (s0_w_owner),
    .aw_block       (s0_aw_block),
    .state_out      ()                                   // 调试用
);

// ---------- Slave 0 AW仲裁 (写锁定期间阻塞) ----------
logic [1:0] s0_aw_req;
logic [1:0] s0_aw_grant;
logic       s0_aw_grant_valid;

// 只有在未锁定时才接受新AW请求
assign s0_aw_req[0] = m0_awvalid && m0_aw_sel_s0 && !s0_aw_block;
assign s0_aw_req[1] = m1_awvalid && m1_aw_sel_s0 && !s0_aw_block;

arbiter_rr #(.NUM_REQ(2)) u_s0_aw_arb (
    .clk         (clk),
    .rst_n       (rst_n),
    .req         (s0_aw_req),
    .grant       (s0_aw_grant),
    .grant_valid (s0_aw_grant_valid),
    .lock_req    (1'b0),
    .unlock      (1'b1)
);

// ---------- S0 AW输出选择 ----------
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

// ---------- W通道路由 (根据锁定状态) ----------
// S0的W来源: 锁定时只接受owner的W
always_comb begin
    if (s0_w_locked) begin
        // 锁定状态: 只有owner可以发送
        if (s0_w_owner == 1'b0) begin
            // M0 is owner
            s0_wvalid = m0_wvalid;
            s0_wdata  = m0_wdata;
            s0_wstrb  = m0_wstrb;
            s0_wlast  = m0_wlast;
        end else begin
            // M1 is owner
            s0_wvalid = m1_wvalid;
            s0_wdata  = m1_wdata;
            s0_wstrb  = m1_wstrb;
            s0_wlast  = m1_wlast;
        end
    end else begin
        // 未锁定: 根据本周期AW winner决定
        // (需要更复杂逻辑处理AW/W同周期情况, 此处简化)
        s0_wvalid = 1'b0;
        s0_wdata  = '0;
        s0_wstrb  = '0;
        s0_wlast  = 1'b0;
    end
end

// ---------- WREADY 分发 ----------
// M0_WREADY: 当M0是某个Slave的W owner时
logic m0_is_s0_w_owner, m0_is_s1_w_owner;
assign m0_is_s0_w_owner = s0_w_locked && (s0_w_owner == 1'b0);
assign m0_is_s1_w_owner = s1_w_locked && (s1_w_owner == 1'b0);

assign m0_wready = (m0_is_s0_w_owner && s0_wready) ||
                   (m0_is_s1_w_owner && s1_wready);

assign m1_wready = (s0_w_locked && s0_w_owner && s0_wready) ||
                   (s1_w_locked && s1_w_owner && s1_wready);
```

### 4.4 Phase B 退出标准

| 检查项 | 标准 |
|-------|------|
| 写锁定 | M0写burst期间, M1的AW被阻塞 |
| WLAST | WLAST后正确解锁, 下一AW可进入 |
| B路由 | BID正确路由回源Master |
| 竞争 | 连续竞争写无死锁, 无数据丢失 |
| Vivado综合 | Timing clean @100MHz (目标FPGA) |

---

## 5. Phase C: Burst全支持

### 5.1 目标与范围

| 项目 | 内容 |
|-----|------|
| **目标** | 支持完整burst (1-256 beats), 窄传输, WSTRB |
| **AXI4特性** | FIXED/INCR/WRAP burst, 所有合法SIZE |
| **预计工时** | 1.5-2周 |

### 5.2 Burst地址生成器

```systemverilog
// ============================================================================
// burst_addr_gen.sv - Burst地址生成器 (Vivado 兼容)
// ============================================================================

module burst_addr_gen
    import axi_xbar_pkg::*;
#(
    parameter int unsigned P_ADDR_WIDTH = ADDR_WIDTH,
    parameter int unsigned P_DATA_WIDTH = DATA_WIDTH
)(
    input  logic [P_ADDR_WIDTH-1:0]     start_addr,
    input  logic [7:0]                  len,          // 0-255 -> 1-256 beats
    input  logic [2:0]                  size,         // 2^size bytes per beat
    input  logic [1:0]                  burst,        // FIXED/INCR/WRAP
    input  logic [7:0]                  beat_cnt,     // 当前beat编号 (0-based)

    output logic [P_ADDR_WIDTH-1:0]     beat_addr,    // 当前beat地址
    output logic                        cross_4kb     // 4KB边界跨越标志
);

    localparam int unsigned MAX_SIZE = $clog2(P_DATA_WIDTH / 8);

    // 对齐掩码
    logic [P_ADDR_WIDTH-1:0] size_mask;
    logic [P_ADDR_WIDTH-1:0] aligned_addr;

    // WRAP 边界
    logic [P_ADDR_WIDTH-1:0] wrap_mask;
    logic [P_ADDR_WIDTH-1:0] wrap_boundary;

    // 地址增量
    logic [P_ADDR_WIDTH-1:0] offset;

    // 计算 size_mask = (1 << size) - 1
    always_comb begin
        size_mask = '0;
        for (int i = 0; i < MAX_SIZE + 1; i++) begin
            if (size == i[2:0]) begin
                size_mask = (1 << i) - 1;
            end
        end
    end

    // 对齐起始地址
    assign aligned_addr = start_addr & ~size_mask;

    // WRAP边界掩码 = (len + 1) * (1 << size) - 1
    // 即 wrap_mask = ((len + 1) << size) - 1
    always_comb begin
        wrap_mask = '0;
        // WRAP burst len 只能是 1,3,7,15 (2,4,8,16 beats)
        case (len)
            8'd1:  wrap_mask = (2  << size) - 1;
            8'd3:  wrap_mask = (4  << size) - 1;
            8'd7:  wrap_mask = (8  << size) - 1;
            8'd15: wrap_mask = (16 << size) - 1;
            default: wrap_mask = '1;  // 非法, 不应发生
        endcase
    end

    // 计算当前beat地址
    always_comb begin
        offset = beat_cnt << size;

        case (burst)
            BURST_FIXED: begin
                // FIXED: 地址不变
                beat_addr = aligned_addr;
            end

            BURST_INCR: begin
                // INCR: 线性递增
                beat_addr = aligned_addr + offset;
            end

            BURST_WRAP: begin
                // WRAP: 在边界内回绕
                beat_addr = (aligned_addr & ~wrap_mask) | ((aligned_addr + offset) & wrap_mask);
            end

            default: begin
                beat_addr = aligned_addr;
            end
        endcase
    end

    // 4KB边界检查 (仅对INCR有意义)
    // 检查: start_addr[11:0] + total_bytes > 4096
    logic [12:0] total_bytes;
    assign total_bytes = (len + 1) << size;
    assign cross_4kb   = (burst == BURST_INCR) &&
                         ({1'b0, start_addr[11:0]} + total_bytes > 13'h1000);

endmodule
```

### 5.3 任务分解

```
Week 1: Burst核心实现
├── Day 1-2: burst_addr_gen
│   ├── [  ] FIXED burst验证
│   ├── [  ] INCR burst验证
│   ├── [  ] WRAP burst验证 (2/4/8/16 beats)
│   └── [  ] 4KB边界检测
│
├── Day 3-4: 窄传输支持
│   ├── [  ] SIZE参数全范围支持
│   ├── [  ] WSTRB 生成/透传
│   ├── [  ] 测试各种 SIZE × DATA_WIDTH 组合
│   └── [  ] unaligned地址测试
│
└── Day 5: LEN全范围
    ├── [  ] LEN=0,1,...,255 测试
    ├── [  ] 长burst (256 beats) 压力测试
    └── [  ] 中断/backpressure 测试

Week 2: 集成与覆盖
├── Day 1-2: 端到端burst测试
│   ├── [  ] FIXED burst读写
│   ├── [  ] INCR burst读写
│   ├── [  ] WRAP burst读写
│   ├── [  ] 混合burst类型
│   └── [  ] backpressure下的burst
│
├── Day 3-4: 覆盖率收集
│   ├── [  ] 定义覆盖点 (见下方)
│   ├── [  ] 随机测试达成覆盖目标
│   └── [  ] 补充corner case
│
└── Day 5: 回归与文档
    ├── [  ] 回归脚本更新
    └── [  ] Phase C 技术文档
```

### 5.4 覆盖点定义 (用于验证)

```systemverilog
// ============================================================================
// 覆盖点定义 (仿真用, Vivado Simulator支持covergroup)
// ============================================================================

`ifndef SYNTHESIS
covergroup cg_burst @(posedge clk);
    // Burst长度分桶
    cp_len: coverpoint dut.m0_arlen {
        bins single     = {0};
        bins short_2    = {1};
        bins short_4    = {[2:3]};
        bins medium_8   = {[4:7]};
        bins medium_16  = {[8:15]};
        bins long_32    = {[16:31]};
        bins long_64    = {[32:63]};
        bins long_128   = {[64:127]};
        bins max_256    = {[128:255]};
    }

    // Burst类型
    cp_burst: coverpoint dut.m0_arburst {
        bins fixed = {2'b00};
        bins incr  = {2'b01};
        bins wrap  = {2'b10};
    }

    // Size
    cp_size: coverpoint dut.m0_arsize {
        bins byte_1  = {3'd0};
        bins byte_2  = {3'd1};
        bins byte_4  = {3'd2};
        bins byte_8  = {3'd3};
    }

    // 交叉覆盖
    cx_burst_len:  cross cp_burst, cp_len;
    cx_burst_size: cross cp_burst, cp_size;
endgroup
`endif
```

### 5.5 Phase C 退出标准

| 检查项 | 标准 |
|-------|------|
| Burst类型 | FIXED/INCR/WRAP 全部 PASS |
| Burst长度 | LEN=0,1,3,7,15,31,63,127,255 覆盖 |
| SIZE | 所有合法SIZE (1/2/4/8 bytes) |
| WSTRB | 窄写正确, byte-enable准确 |
| 覆盖率 | burst相关bins > 90% hit |

---

## 6. Phase D: 乱序/保序规范化

### 6.1 目标与范围

| 项目 | 内容 |
|-----|------|
| **目标** | 同ID保序, 不同ID可乱序 |
| **核心** | 返回合并点不破坏顺序规则 |
| **预计工时** | 1.5周 |

### 6.2 顺序规则说明

```
AXI4 Ordering Rules:
═══════════════════════════════════════════════════════════════
1. 同ID, 同方向 (读或写): 必须保序
   例: M0 发送 AR(ID=1, addr=A), AR(ID=1, addr=B)
   返回必须先 A 后 B

2. 不同ID: 可乱序
   例: M0 发送 AR(ID=1, addr=A), AR(ID=2, addr=B)
   返回可以先 B 后 A

3. 读写之间: 无硬性顺序要求 (AXI4基础协议)
═══════════════════════════════════════════════════════════════
Crossbar 返回合并点的挑战:
- M0 可能同时从 S0/S1 收到返回
- 如果 S0 返回 ID=1, S1 也返回 ID=1 -> 必须按发送顺序交付
- 如果 S0 返回 ID=1, S1 返回 ID=2 -> 可任意选择
```

### 6.3 保序实现策略 (简化版, 推荐)

```systemverilog
// ============================================================================
// 保序策略: 使用 per-ID 活跃追踪
// 简化假设: 同一ID不会同时发往不同Slave (常见场景)
// ============================================================================

module resp_merge_ordered #(
    parameter int unsigned DATA_WIDTH  = 64,
    parameter int unsigned ID_WIDTH    = 4,
    parameter int unsigned NUM_SOURCES = 2
)(
    input  logic                        clk,
    input  logic                        rst_n,

    // 输入源
    input  logic [NUM_SOURCES-1:0]      src_valid,
    output logic [NUM_SOURCES-1:0]      src_ready,
    input  logic [DATA_WIDTH-1:0]       src_data  [NUM_SOURCES],
    input  logic [ID_WIDTH-1:0]         src_id    [NUM_SOURCES],
    input  logic [NUM_SOURCES-1:0]      src_last,     // 对R通道: RLAST

    // 输出
    output logic                        dst_valid,
    input  logic                        dst_ready,
    output logic [DATA_WIDTH-1:0]       dst_data
);

    // 记录每个ID当前活跃的源 (用于burst中间beat保持)
    logic [NUM_SOURCES-1:0] id_active_src [2**ID_WIDTH];
    logic                   id_in_burst   [2**ID_WIDTH];

    // 仲裁逻辑
    logic [NUM_SOURCES-1:0] grant;
    logic                   grant_valid;

    // 决定本拍选择哪个源
    always_comb begin
        grant = '0;
        grant_valid = 1'b0;

        // 优先检查是否有正在进行的burst需要继续
        for (int i = 0; i < NUM_SOURCES; i++) begin
            if (src_valid[i]) begin
                logic [ID_WIDTH-1:0] this_id;
                this_id = src_id[i];

                // 如果这个ID正在从这个源接收burst, 继续
                if (id_in_burst[this_id] && id_active_src[this_id][i]) begin
                    grant[i]    = 1'b1;
                    grant_valid = 1'b1;
                    break;  // 找到一个就退出
                end
            end
        end

        // 如果没有活跃burst, 做普通round-robin
        if (!grant_valid) begin
            // 简化: 固定优先级, 实际可用RR
            for (int i = 0; i < NUM_SOURCES; i++) begin
                if (src_valid[i]) begin
                    grant[i]    = 1'b1;
                    grant_valid = 1'b1;
                    break;
                end
            end
        end
    end

    // 输出
    always_comb begin
        dst_valid = grant_valid;
        dst_data  = '0;
        src_ready = '0;

        for (int i = 0; i < NUM_SOURCES; i++) begin
            if (grant[i]) begin
                dst_data     = src_data[i];
                src_ready[i] = dst_ready;
            end
        end
    end

    // 更新 per-ID 追踪状态
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < 2**ID_WIDTH; i++) begin
                id_active_src[i] <= '0;
                id_in_burst[i]   <= 1'b0;
            end
        end else begin
            for (int i = 0; i < NUM_SOURCES; i++) begin
                if (grant[i] && dst_ready && src_valid[i]) begin
                    logic [ID_WIDTH-1:0] this_id;
                    this_id = src_id[i];

                    if (src_last[i]) begin
                        // burst结束
                        id_in_burst[this_id]   <= 1'b0;
                        id_active_src[this_id] <= '0;
                    end else begin
                        // burst中间beat
                        id_in_burst[this_id]      <= 1'b1;
                        id_active_src[this_id]    <= '0;
                        id_active_src[this_id][i] <= 1'b1;
                    end
                end
            end
        end
    end

endmodule
```

### 6.4 任务分解

```
Week 1: 保序实现
├── Day 1-2: 顺序追踪机制
│   ├── [  ] per-ID 状态跟踪
│   ├── [  ] burst中间beat锁定
│   └── [  ] RLAST/WLAST 解锁
│
├── Day 3-4: resp_merge_ordered
│   ├── [  ] 实现与单元测试
│   ├── [  ] 替换原 resp_merge
│   └── [  ] 集成到顶层
│
└── Day 5: 基础保序测试
    ├── [  ] 同ID保序验证
    ├── [  ] 不同ID乱序验证
    └── [  ] 混合场景

Week 2 (前半): 压力测试
├── Day 1-2: 随机压力测试
│   ├── [  ] 大量outstanding
│   ├── [  ] 随机ID分配
│   ├── [  ] 随机backpressure
│   ├── [  ] 死锁检测 (watchdog)
│   └── [  ] 10K+ 事务无错误
│
└── Day 3: 回归固化
    ├── [  ] 顺序相关测试用例
    └── [  ] 回归脚本更新
```

### 6.5 Phase D 退出标准

| 检查项 | 标准 |
|-------|------|
| 同ID保序 | 任意场景下同ID返回顺序=发送顺序 |
| 不同ID乱序 | Slave乱序返回时正确处理 |
| 死锁 | 10K+随机事务无死锁 |
| Outstanding | MAX_OUTSTANDING同时飞行正确 |

---

## 7. Phase E: 工程化与质量

### 7.1 目标与范围

| 项目 | 内容 |
|-----|------|
| **目标** | FPGA可用, 文档齐全, 回归可复现 |
| **交付** | 完整Vivado工程 |
| **预计工时** | 1周 |

### 7.2 任务清单

```
Vivado 综合与实现
├── [  ] 创建完整 Vivado 工程
├── [  ] 约束文件 (XDC)
│   ├── 时钟约束: 100MHz / 200MHz
│   ├── IO约束 (如需上板)
│   └── 时序例外 (如有)
├── [  ] 综合报告分析
│   ├── 资源利用 (LUT/FF/BRAM)
│   ├── 时序报告 (WNS/TNS)
│   └── 功耗估算
├── [  ] 时序优化 (如需)
│   ├── 寄存器插入点调整
│   ├── FIFO深度调优
│   └── 关键路径分析
└── [  ] 生成 bit 文件 (可选上板)

代码质量
├── [  ] Vivado Lint 检查
│   ├── 0 Error
│   ├── Warning 分类处理
│   └── 代码规范检查
├── [  ] 仿真覆盖率报告
└── [  ] (可选) 形式验证

文档
├── [  ] spec.md: 功能规格
├── [  ] arch.md: 微架构设计
├── [  ] verification_plan.md: 验证计划
├── [  ] results.md: 测试结果汇总
└── [  ] README.md: 快速开始

回归脚本
├── [  ] run_sim.tcl (Vivado Simulator)
├── [  ] run_regression.sh
│   ├── 支持多seed运行
│   ├── 结果汇总
│   └── 覆盖率合并
└── [  ] Makefile (可选)
```

### 7.3 Vivado XDC 约束模板

```tcl
# ============================================================================
# axi_xbar_2x2.xdc - Vivado 约束文件
# ============================================================================

# ---------- 时钟约束 ----------
create_clock -period 10.000 -name clk [get_ports clk]
# 100MHz = 10ns period

# 如果是 200MHz:
# create_clock -period 5.000 -name clk [get_ports clk]

# ---------- 输入延迟 ----------
set_input_delay -clock clk -max 2.0 [get_ports {m0_* m1_*}]
set_input_delay -clock clk -min 0.5 [get_ports {m0_* m1_*}]

set_input_delay -clock clk -max 2.0 [get_ports {s0_*ready s0_b* s0_r* s1_*ready s1_b* s1_r*}]
set_input_delay -clock clk -min 0.5 [get_ports {s0_*ready s0_b* s0_r* s1_*ready s1_b* s1_r*}]

# ---------- 输出延迟 ----------
set_output_delay -clock clk -max 2.0 [get_ports {m0_*ready m0_b* m0_r* m1_*ready m1_b* m1_r*}]
set_output_delay -clock clk -min 0.5 [get_ports {m0_*ready m0_b* m0_r* m1_*ready m1_b* m1_r*}]

set_output_delay -clock clk -max 2.0 [get_ports {s0_a* s0_w* s1_a* s1_w*}]
set_output_delay -clock clk -min 0.5 [get_ports {s0_a* s0_w* s1_a* s1_w*}]

# ---------- 复位 ----------
set_false_path -from [get_ports rst_n]

# ---------- 可选: 调试信号 ----------
# set_property MARK_DEBUG true [get_nets {u_xbar/s0_w_locked}]
```

### 7.4 Phase E 退出标准

| 检查项 | 标准 |
|-------|------|
| Vivado综合 | 0 Error, 0 Critical Warning |
| 时序 | WNS > 0 @100MHz (目标FPGA) |
| 资源 | 合理范围 (记录LUT/FF/BRAM) |
| 回归 | 一键运行, 结果可复现 |
| 文档 | 4份核心文档完整 |

---

## 8. 验证架构

### 8.1 验证环境结构 (Vivado Simulator 兼容)

```
┌─────────────────────────────────────────────────────────────────────┐
│                    Testbench (tb_axi_xbar_2x2.sv)                   │
├─────────────────────────────────────────────────────────────────────┤
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │                    Scoreboard / Checker                      │   │
│  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────────┐   │   │
│  │  │ Memory Model │  │ ID Tracker   │  │ Order Checker    │   │   │
│  │  └──────────────┘  └──────────────┘  └──────────────────┘   │   │
│  └─────────────────────────────────────────────────────────────┘   │
│                                                                     │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  ┌─────────┐│
│  │ M0 Driver    │  │ M1 Driver    │  │ S0 Model     │  │S1 Model ││
│  │ (task-based) │  │ (task-based) │  │ (responder)  │  │(respndr)││
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘  └────┬────┘│
│         │                 │                 │               │      │
│  ═══════╪═════════════════╪═════════════════╪═══════════════╪═════ │
│         │      ┌──────────┴──────────┐      │               │      │
│         │      │   AXI4 Crossbar     │      │               │      │
│         └──────┤       (DUT)         ├──────┘               │      │
│                └─────────────────────┘                             │
└─────────────────────────────────────────────────────────────────────┘
```

### 8.2 简化 Testbench (非UVM, Vivado兼容)

```systemverilog
// ============================================================================
// tb_axi_xbar_2x2.sv - 顶层测试平台
// ============================================================================

`timescale 1ns / 1ps

module tb_axi_xbar_2x2;

    import axi_xbar_pkg::*;

    // ---------- 参数 ----------
    localparam int CLK_PERIOD = 10;  // 100MHz

    // ---------- 时钟与复位 ----------
    logic clk;
    logic rst_n;

    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    initial begin
        rst_n = 1'b0;
        repeat(10) @(posedge clk);
        rst_n = 1'b1;
    end

    // ---------- DUT 信号 ----------
    // Master 0
    logic                     m0_awvalid, m0_awready;
    logic [ID_WIDTH-1:0]      m0_awid;
    logic [ADDR_WIDTH-1:0]    m0_awaddr;
    logic [7:0]               m0_awlen;
    logic [2:0]               m0_awsize;
    logic [1:0]               m0_awburst;
    // ... (其他信号)

    logic                     m0_wvalid, m0_wready;
    logic [DATA_WIDTH-1:0]    m0_wdata;
    logic [STRB_WIDTH-1:0]    m0_wstrb;
    logic                     m0_wlast;

    logic                     m0_bvalid, m0_bready;
    logic [ID_WIDTH-1:0]      m0_bid;
    logic [1:0]               m0_bresp;

    logic                     m0_arvalid, m0_arready;
    logic [ID_WIDTH-1:0]      m0_arid;
    logic [ADDR_WIDTH-1:0]    m0_araddr;
    logic [7:0]               m0_arlen;
    logic [2:0]               m0_arsize;
    logic [1:0]               m0_arburst;
    // ... (其他信号)

    logic                     m0_rvalid, m0_rready;
    logic [ID_WIDTH-1:0]      m0_rid;
    logic [DATA_WIDTH-1:0]    m0_rdata;
    logic [1:0]               m0_rresp;
    logic                     m0_rlast;

    // Master 1, Slave 0, Slave 1 信号 (类似, 省略)

    // ---------- DUT 实例 ----------
    axi_xbar_2x2 u_dut (
        .clk        (clk),
        .rst_n      (rst_n),
        // M0
        .m0_awvalid (m0_awvalid),
        .m0_awready (m0_awready),
        // ... 连接所有信号
    );

    // ---------- Memory Model (Slave 响应器) ----------
    logic [7:0] mem_s0 [logic [ADDR_WIDTH-1:0]];  // 关联数组
    logic [7:0] mem_s1 [logic [ADDR_WIDTH-1:0]];

    // ---------- 测试任务 ----------
    // 单笔读任务 (Master 0)
    task automatic m0_single_read(
        input  logic [ADDR_WIDTH-1:0] addr,
        input  logic [ID_WIDTH-1:0]   id,
        output logic [DATA_WIDTH-1:0] rdata,
        output logic [1:0]            rresp
    );
        // 发送AR
        m0_arvalid <= 1'b1;
        m0_araddr  <= addr;
        m0_arid    <= id;
        m0_arlen   <= 8'd0;  // 单beat
        m0_arsize  <= $clog2(DATA_WIDTH/8);
        m0_arburst <= BURST_INCR;
        m0_arlock  <= 1'b0;
        m0_arcache <= 4'b0;
        m0_arprot  <= 3'b0;
        m0_arqos   <= 4'b0;
        m0_arregion <= 4'b0;

        @(posedge clk);
        while (!m0_arready) @(posedge clk);
        m0_arvalid <= 1'b0;

        // 等待R
        m0_rready <= 1'b1;
        while (!m0_rvalid) @(posedge clk);
        rdata = m0_rdata;
        rresp = m0_rresp;
        @(posedge clk);
        m0_rready <= 1'b0;
    endtask

    // 单笔写任务 (Master 0)
    task automatic m0_single_write(
        input  logic [ADDR_WIDTH-1:0] addr,
        input  logic [ID_WIDTH-1:0]   id,
        input  logic [DATA_WIDTH-1:0] wdata,
        output logic [1:0]            bresp
    );
        // 发送AW
        m0_awvalid <= 1'b1;
        m0_awaddr  <= addr;
        m0_awid    <= id;
        m0_awlen   <= 8'd0;
        m0_awsize  <= $clog2(DATA_WIDTH/8);
        m0_awburst <= BURST_INCR;
        // ...

        @(posedge clk);
        while (!m0_awready) @(posedge clk);
        m0_awvalid <= 1'b0;

        // 发送W
        m0_wvalid <= 1'b1;
        m0_wdata  <= wdata;
        m0_wstrb  <= '1;
        m0_wlast  <= 1'b1;

        @(posedge clk);
        while (!m0_wready) @(posedge clk);
        m0_wvalid <= 1'b0;

        // 等待B
        m0_bready <= 1'b1;
        while (!m0_bvalid) @(posedge clk);
        bresp = m0_bresp;
        @(posedge clk);
        m0_bready <= 1'b0;
    endtask

    // ---------- 测试用例 ----------
    initial begin
        logic [DATA_WIDTH-1:0] rdata;
        logic [1:0] resp;

        // 初始化
        m0_awvalid = 0; m0_wvalid = 0; m0_bready = 0;
        m0_arvalid = 0; m0_rready = 0;
        // ... (初始化所有信号)

        // 等待复位
        wait(rst_n);
        repeat(5) @(posedge clk);

        $display("===== Test 1: M0 -> S0 single read =====");
        m0_single_read(32'h0000_1000, 4'd1, rdata, resp);
        if (resp == RESP_OKAY) $display("PASS: M0->S0 read");
        else $display("FAIL: M0->S0 read, resp=%b", resp);

        $display("===== Test 2: M0 -> S0 single write =====");
        m0_single_write(32'h0000_2000, 4'd2, 64'hDEAD_BEEF_CAFE_BABE, resp);
        if (resp == RESP_OKAY) $display("PASS: M0->S0 write");
        else $display("FAIL: M0->S0 write, resp=%b", resp);

        // 更多测试...

        $display("===== All tests completed =====");
        $finish;
    end

    // ---------- 波形 ----------
    initial begin
        $dumpfile("tb_axi_xbar_2x2.vcd");
        $dumpvars(0, tb_axi_xbar_2x2);
    end

endmodule
```

### 8.3 Slave Memory Model

```systemverilog
// ============================================================================
// axi_slave_mem_model.sv - AXI4 Slave 内存模型 (Vivado 仿真用)
// ============================================================================

module axi_slave_mem_model
    import axi_xbar_pkg::*;
#(
    parameter int unsigned P_ID_WIDTH   = SLAVE_ID_WIDTH,
    parameter int unsigned P_ADDR_WIDTH = ADDR_WIDTH,
    parameter int unsigned P_DATA_WIDTH = DATA_WIDTH,
    parameter int unsigned RESP_DELAY   = 1    // 响应延迟周期
)(
    input  logic                        clk,
    input  logic                        rst_n,

    // AXI4 Slave Interface
    // AW
    input  logic                        awvalid,
    output logic                        awready,
    input  logic [P_ID_WIDTH-1:0]       awid,
    input  logic [P_ADDR_WIDTH-1:0]     awaddr,
    input  logic [7:0]                  awlen,
    input  logic [2:0]                  awsize,
    input  logic [1:0]                  awburst,

    // W
    input  logic                        wvalid,
    output logic                        wready,
    input  logic [P_DATA_WIDTH-1:0]     wdata,
    input  logic [P_DATA_WIDTH/8-1:0]   wstrb,
    input  logic                        wlast,

    // B
    output logic                        bvalid,
    input  logic                        bready,
    output logic [P_ID_WIDTH-1:0]       bid,
    output logic [1:0]                  bresp,

    // AR
    input  logic                        arvalid,
    output logic                        arready,
    input  logic [P_ID_WIDTH-1:0]       arid,
    input  logic [P_ADDR_WIDTH-1:0]     araddr,
    input  logic [7:0]                  arlen,
    input  logic [2:0]                  arsize,
    input  logic [1:0]                  arburst,

    // R
    output logic                        rvalid,
    input  logic                        rready,
    output logic [P_ID_WIDTH-1:0]       rid,
    output logic [P_DATA_WIDTH-1:0]     rdata,
    output logic [1:0]                  rresp,
    output logic                        rlast
);

    // 内存存储 (使用关联数组, 仅仿真)
    logic [7:0] mem [logic [P_ADDR_WIDTH-1:0]];

    // 写状态
    typedef enum logic [1:0] {
        WR_IDLE,
        WR_DATA,
        WR_RESP
    } wr_state_e;

    wr_state_e wr_state;
    logic [P_ID_WIDTH-1:0]   wr_id;
    logic [P_ADDR_WIDTH-1:0] wr_addr;
    logic [7:0]              wr_len;
    logic [2:0]              wr_size;
    logic [1:0]              wr_burst;
    logic [7:0]              wr_cnt;

    // 读状态
    typedef enum logic [1:0] {
        RD_IDLE,
        RD_DATA
    } rd_state_e;

    rd_state_e rd_state;
    logic [P_ID_WIDTH-1:0]   rd_id;
    logic [P_ADDR_WIDTH-1:0] rd_addr;
    logic [7:0]              rd_len;
    logic [2:0]              rd_size;
    logic [1:0]              rd_burst;
    logic [7:0]              rd_cnt;

    // 计算下一个地址 (简化版, 只支持INCR)
    function automatic logic [P_ADDR_WIDTH-1:0] next_addr(
        input logic [P_ADDR_WIDTH-1:0] addr,
        input logic [2:0]              size,
        input logic [1:0]              burst
    );
        if (burst == BURST_FIXED) return addr;
        else return addr + (1 << size);
    endfunction

    // ========== 写通道 ==========
    assign awready = (wr_state == WR_IDLE);
    assign wready  = (wr_state == WR_DATA);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_state <= WR_IDLE;
            bvalid   <= 1'b0;
        end else begin
            case (wr_state)
                WR_IDLE: begin
                    bvalid <= 1'b0;
                    if (awvalid && awready) begin
                        wr_id    <= awid;
                        wr_addr  <= awaddr;
                        wr_len   <= awlen;
                        wr_size  <= awsize;
                        wr_burst <= awburst;
                        wr_cnt   <= 0;
                        wr_state <= WR_DATA;
                    end
                end

                WR_DATA: begin
                    if (wvalid && wready) begin
                        // 写入内存 (按byte)
                        for (int i = 0; i < P_DATA_WIDTH/8; i++) begin
                            if (wstrb[i]) begin
                                mem[wr_addr + i] <= wdata[i*8 +: 8];
                            end
                        end

                        if (wlast) begin
                            wr_state <= WR_RESP;
                            bvalid   <= 1'b1;
                            bid      <= wr_id;
                            bresp    <= RESP_OKAY;
                        end else begin
                            wr_addr <= next_addr(wr_addr, wr_size, wr_burst);
                            wr_cnt  <= wr_cnt + 1;
                        end
                    end
                end

                WR_RESP: begin
                    if (bvalid && bready) begin
                        bvalid   <= 1'b0;
                        wr_state <= WR_IDLE;
                    end
                end

                default: wr_state <= WR_IDLE;
            endcase
        end
    end

    // ========== 读通道 ==========
    assign arready = (rd_state == RD_IDLE);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rd_state <= RD_IDLE;
            rvalid   <= 1'b0;
        end else begin
            case (rd_state)
                RD_IDLE: begin
                    rvalid <= 1'b0;
                    if (arvalid && arready) begin
                        rd_id    <= arid;
                        rd_addr  <= araddr;
                        rd_len   <= arlen;
                        rd_size  <= arsize;
                        rd_burst <= arburst;
                        rd_cnt   <= 0;
                        rd_state <= RD_DATA;
                        rvalid   <= 1'b1;
                        rid      <= arid;
                        rresp    <= RESP_OKAY;
                        rlast    <= (arlen == 0);
                        // 读取数据
                        for (int i = 0; i < P_DATA_WIDTH/8; i++) begin
                            if (mem.exists(araddr + i))
                                rdata[i*8 +: 8] <= mem[araddr + i];
                            else
                                rdata[i*8 +: 8] <= 8'hXX;  // 未初始化
                        end
                    end
                end

                RD_DATA: begin
                    if (rvalid && rready) begin
                        if (rlast) begin
                            rvalid   <= 1'b0;
                            rd_state <= RD_IDLE;
                        end else begin
                            rd_cnt  <= rd_cnt + 1;
                            rd_addr <= next_addr(rd_addr, rd_size, rd_burst);
                            rlast   <= (rd_cnt + 1 == rd_len);
                            // 读取下一个数据
                            for (int i = 0; i < P_DATA_WIDTH/8; i++) begin
                                logic [P_ADDR_WIDTH-1:0] next_a;
                                next_a = next_addr(rd_addr, rd_size, rd_burst);
                                if (mem.exists(next_a + i))
                                    rdata[i*8 +: 8] <= mem[next_a + i];
                                else
                                    rdata[i*8 +: 8] <= 8'hXX;
                            end
                        end
                    end
                end

                default: rd_state <= RD_IDLE;
            endcase
        end
    end

endmodule
```

### 8.4 测试计划矩阵

| 类别 | 测试用例 | 优先级 | Phase |
|-----|---------|--------|-------|
| **基本路由** | M0→S0 单读 | P0 | A |
| | M1→S1 单读 | P0 | A |
| | M0→S0 单写 | P0 | B |
| | M1→S1 单写 | P0 | B |
| | M0→S1, M1→S0 交叉 | P1 | A/B |
| **仲裁** | M0/M1 同时读S0 | P0 | A |
| | M0/M1 同时写S0 | P0 | B |
| | Round-robin 公平性 | P1 | A/B |
| **写锁定** | Burst写期间竞争 | P0 | B |
| | WLAST后立即解锁 | P0 | B |
| | 背靠背burst写 | P1 | B |
| **返回合并** | S0/S1 同时返回给M0 | P0 | A |
| | 同ID保序 | P1 | D |
| | 不同ID乱序 | P1 | D |
| **Burst** | INCR burst (各长度) | P0 | C |
| | FIXED burst | P1 | C |
| | WRAP burst | P1 | C |
| **窄传输** | SIZE=1 byte | P1 | C |
| | Unaligned地址 | P1 | C |
| **错误** | DECERR (地址miss) | P1 | A |
| **Backpressure** | RREADY 随机 | P1 | C |
| | WREADY 随机 | P1 | C |
| **压力** | 10K+ 随机事务 | P0 | D |
| | MAX_OUTSTANDING | P1 | D |

---

## 9. 时间线与里程碑

### 9.1 Gantt 图

```
Week:  1    2    3    4    5    6    7    8    9
       ├────┼────┼────┼────┼────┼────┼────┼────┤

Phase A: 骨架与读通道
       ████████████
       [Pkg] [AR/R] [集成]

Phase B: 写通道完整
            ██████████████
            [AW/W] [B] [混合]

Phase C: Burst全支持
                   ██████████
                   [Burst] [覆盖]

Phase D: 乱序/保序
                        ████████
                        [保序] [压力]

Phase E: 工程化
                              ██████
                              [综合][文档]

验证 (并行):
       ────────────────────────────────────────
       [基础TB] → [Directed] → [Random] → [回归]

里程碑:
       M1       M2       M3       M4       M5
       ↓        ↓        ↓        ↓        ↓
       AR/R通过  写通道通过 Burst覆盖 保序验证  Final
```

### 9.2 里程碑定义

| 里程碑 | 周次 | 完成标准 |
|-------|------|---------|
| M1 | Week 2 | AR/R通道PASS, Vivado综合无Error |
| M2 | Week 4 | AW/W/B全通, 写锁定验证PASS |
| M3 | Week 6 | Burst全支持, 覆盖率>80% |
| M4 | Week 7.5 | 同ID保序, 10K+事务无死锁 |
| M5 | Week 9 | Vivado时序clean, 文档完整 |

### 9.3 风险与对策

| 风险 | 对策 |
|-----|------|
| W通道锁定复杂度 | 严格per-slave FSM, 先正确后性能 |
| 返回合并导致乱序 | 简化策略: 同ID不并发访问不同Slave |
| Vivado时序不满足 | 插入skid buffer, 调整FIFO深度 |
| Scope失控 | 阶段化验收, 每Phase可独立演示 |

---

## 附录A: 仓库结构

```
axi4_2x2_crossbar/
├── README.md
├── LICENSE
│
├── rtl/
│   ├── axi_xbar_pkg.sv           # Package (参数/类型)
│   ├── axi_xbar_2x2.sv           # 顶层模块
│   ├── addr_decode.sv            # 地址译码
│   ├── arbiter_rr.sv             # Round-Robin仲裁器
│   ├── write_lock_fsm.sv         # 写锁定FSM
│   ├── id_remap.sv               # ID改写
│   ├── resp_merge.sv             # 响应合并 (简单版)
│   ├── resp_merge_ordered.sv     # 响应合并 (保序版)
│   ├── skid_buffer.sv            # Skid缓冲
│   ├── fifo_sync.sv              # 同步FIFO
│   └── burst_addr_gen.sv         # Burst地址生成
│
├── sim/
│   ├── tb_axi_xbar_2x2.sv        # 顶层测试平台
│   ├── axi_slave_mem_model.sv    # Slave内存模型
│   ├── axi_xbar_param_check.sv   # 参数检查 (仿真用)
│   ├── test_basic.sv             # 基础测试
│   ├── test_burst.sv             # Burst测试
│   ├── test_stress.sv            # 压力测试
│   └── run_sim.tcl               # Vivado仿真脚本
│
├── vivado/
│   ├── axi_xbar_2x2.xpr          # Vivado工程 (gitignore)
│   ├── create_project.tcl        # 工程创建脚本
│   ├── constraints/
│   │   └── axi_xbar_2x2.xdc      # 约束文件
│   └── scripts/
│       ├── run_synth.tcl         # 综合脚本
│       └── run_impl.tcl          # 实现脚本
│
├── doc/
│   ├── spec.md                   # 功能规格
│   ├── arch.md                   # 微架构设计
│   ├── verification_plan.md      # 验证计划
│   └── results.md                # 测试结果
│
└── scripts/
    ├── run_regression.sh         # 回归脚本
    └── Makefile                  # 可选
```

---

## 附录B: 面试讲解要点 (5分钟版)

### 1. 为什么写方向必须 lock until WLAST?

> "AXI4的W通道没有WID信号, 所以写数据必须和AW请求严格对应。当M0和M1同时请求写S0时, Crossbar必须锁定W路径给winner, 直到WLAST出现, 才能切换。否则两个burst的W数据会交错混乱。"

### 2. Crossbar返回合并为何需要仲裁/缓冲?

> "每个Master只有一条R通道入口, 但可能同时从S0和S1收到返回。这时需要合并仲裁决定哪一路先进入Master, 未被选中的必须backpressure或缓冲, 否则会丢数据。"

### 3. ID改写如何实现返回路由与乱序支持?

> "发送时把Master编号拼到ID高位: OUT_ID = {master_id, orig_id}。Slave返回时, 用RID/BID的高位确定路由回哪个Master, 低位还原原始ID。同ID保序由合并仲裁的per-ID追踪保证。"

### 4. 这个项目在FPGA上实现的挑战?

> "主要是时序优化。AXI握手信号有ready环路风险, 我通过skid buffer切断组合路径。另外参数化设计需要确保所有generate block在综合时展开正确, 用Vivado的elaborate检查确认。"

---

*文档版本: v2.0 (Vivado 兼容版)*
*最后更新: 2025年*
