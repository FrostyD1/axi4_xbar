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
    output logic [$clog2(DEPTH+1)-1:0] level
);

    localparam int unsigned ADDR_WIDTH = $clog2(DEPTH);

    // 存储
    logic [DATA_WIDTH-1:0] mem [DEPTH];

    // 指针 (多一位用于区分空满)
    logic [ADDR_WIDTH:0] wr_ptr_q;
    logic [ADDR_WIDTH:0] rd_ptr_q;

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

    // 读数据 (组合输出)
    assign rd_data = mem[rd_addr];

    // 指针更新
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr_q <= '0;
            rd_ptr_q <= '0;
        end else begin
            if (wr_en && !full) begin
                wr_ptr_q <= wr_ptr_q + 1'b1;
            end
            if (rd_en && !empty) begin
                rd_ptr_q <= rd_ptr_q + 1'b1;
            end
        end
    end

    // 写存储
    always_ff @(posedge clk) begin
        if (wr_en && !full) begin
            mem[wr_addr] <= wr_data;
        end
    end

endmodule
