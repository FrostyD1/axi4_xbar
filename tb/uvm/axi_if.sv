// ============================================================================
// axi_if.sv - AXI4 接口定义
// ============================================================================

interface axi_if #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
)(
    input logic clk,
    input logic rst_n
);

    // ========================================================================
    // AW Channel
    // ========================================================================
    logic                       awvalid;
    logic                       awready;
    logic [ID_WIDTH-1:0]        awid;
    logic [ADDR_WIDTH-1:0]      awaddr;
    logic [7:0]                 awlen;
    logic [2:0]                 awsize;
    logic [1:0]                 awburst;
    logic                       awlock;
    logic [3:0]                 awcache;
    logic [2:0]                 awprot;
    logic [3:0]                 awqos;
    logic [3:0]                 awregion;

    // ========================================================================
    // W Channel
    // ========================================================================
    logic                       wvalid;
    logic                       wready;
    logic [DATA_WIDTH-1:0]      wdata;
    logic [STRB_WIDTH-1:0]      wstrb;
    logic                       wlast;

    // ========================================================================
    // B Channel
    // ========================================================================
    logic                       bvalid;
    logic                       bready;
    logic [ID_WIDTH-1:0]        bid;
    logic [1:0]                 bresp;

    // ========================================================================
    // AR Channel
    // ========================================================================
    logic                       arvalid;
    logic                       arready;
    logic [ID_WIDTH-1:0]        arid;
    logic [ADDR_WIDTH-1:0]      araddr;
    logic [7:0]                 arlen;
    logic [2:0]                 arsize;
    logic [1:0]                 arburst;
    logic                       arlock;
    logic [3:0]                 arcache;
    logic [2:0]                 arprot;
    logic [3:0]                 arqos;
    logic [3:0]                 arregion;

    // ========================================================================
    // R Channel
    // ========================================================================
    logic                       rvalid;
    logic                       rready;
    logic [ID_WIDTH-1:0]        rid;
    logic [DATA_WIDTH-1:0]      rdata;
    logic [1:0]                 rresp;
    logic                       rlast;

    // ========================================================================
    // Clocking Blocks
    // ========================================================================

    // Master Driver Clocking Block
    // input #1step: sample at Preponed region (see stable values)
    // output #0: drive at clock edge (sync with RTL)
    clocking mst_drv_cb @(posedge clk);
        default input #1step output #0;
        // AW
        output awvalid, awid, awaddr, awlen, awsize, awburst, awlock, awcache, awprot, awqos, awregion;
        input  awready;
        // W
        output wvalid, wdata, wstrb, wlast;
        input  wready;
        // B
        input  bvalid, bid, bresp;
        output bready;
        // AR
        output arvalid, arid, araddr, arlen, arsize, arburst, arlock, arcache, arprot, arqos, arregion;
        input  arready;
        // R
        input  rvalid, rid, rdata, rresp, rlast;
        output rready;
    endclocking

    // Slave Driver Clocking Block
    // input #1step: sample at Preponed region (see stable values)
    // output #0: drive at clock edge (sync with RTL)
    // NOTE: Signals driven with direct assignment (for timing) are removed from output list:
    //       awready, wready, arready, rvalid, rid, rdata, rresp, rlast
    //       These are driven directly via vif.signal = value to avoid NBA timing issues
    clocking slv_drv_cb @(posedge clk);
        default input #1step output #0;
        // AW
        input  awvalid, awid, awaddr, awlen, awsize, awburst, awlock, awcache, awprot, awqos, awregion;
        // awready driven directly
        // W
        input  wvalid, wdata, wstrb, wlast;
        // wready driven directly
        // B
        output bvalid, bid, bresp;
        input  bready;
        // AR
        input  arvalid, arid, araddr, arlen, arsize, arburst, arlock, arcache, arprot, arqos, arregion;
        // arready driven directly
        // R - all outputs driven directly
        input  rready;
    endclocking

    // Monitor Clocking Block
    clocking mon_cb @(posedge clk);
        default input #1step;
        // AW
        input awvalid, awready, awid, awaddr, awlen, awsize, awburst, awlock, awcache, awprot, awqos, awregion;
        // W
        input wvalid, wready, wdata, wstrb, wlast;
        // B
        input bvalid, bready, bid, bresp;
        // AR
        input arvalid, arready, arid, araddr, arlen, arsize, arburst, arlock, arcache, arprot, arqos, arregion;
        // R
        input rvalid, rready, rid, rdata, rresp, rlast;
    endclocking

    // ========================================================================
    // Modports
    // ========================================================================

    modport master (
        clocking mst_drv_cb,
        input clk, rst_n
    );

    modport slave (
        clocking slv_drv_cb,
        input clk, rst_n
    );

    modport monitor (
        clocking mon_cb,
        input clk, rst_n
    );

    // ========================================================================
    // 直接连接用Modport (不使用clocking block)
    // ========================================================================

    modport master_port (
        input  clk, rst_n,
        output awvalid, awid, awaddr, awlen, awsize, awburst, awlock, awcache, awprot, awqos, awregion,
        input  awready,
        output wvalid, wdata, wstrb, wlast,
        input  wready,
        input  bvalid, bid, bresp,
        output bready,
        output arvalid, arid, araddr, arlen, arsize, arburst, arlock, arcache, arprot, arqos, arregion,
        input  arready,
        input  rvalid, rid, rdata, rresp, rlast,
        output rready
    );

    modport slave_port (
        input  clk, rst_n,
        input  awvalid, awid, awaddr, awlen, awsize, awburst, awlock, awcache, awprot, awqos, awregion,
        output awready,
        input  wvalid, wdata, wstrb, wlast,
        output wready,
        output bvalid, bid, bresp,
        input  bready,
        input  arvalid, arid, araddr, arlen, arsize, arburst, arlock, arcache, arprot, arqos, arregion,
        output arready,
        output rvalid, rid, rdata, rresp, rlast,
        input  rready
    );

endinterface
