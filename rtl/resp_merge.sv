// ============================================================================
// resp_merge.sv - 响应合并仲裁 (R/B通道, 多源合并到单Master)
// ============================================================================

module resp_merge #(
    parameter int unsigned DATA_WIDTH  = 64,
    parameter int unsigned NUM_SOURCES = 2
)(
    input  logic                        clk,
    input  logic                        rst_n,

    // 多个输入源 (来自不同Slave)
    input  logic [NUM_SOURCES-1:0]      src_valid,
    output logic [NUM_SOURCES-1:0]      src_ready,
    input  logic [DATA_WIDTH-1:0]       src_data  [NUM_SOURCES],

    // 单个输出 (到Master)
    output logic                        dst_valid,
    input  logic                        dst_ready,
    output logic [DATA_WIDTH-1:0]       dst_data,
    output logic [$clog2(NUM_SOURCES)-1:0] dst_src_idx
);

    // 仲裁授权
    logic [NUM_SOURCES-1:0] grant;
    logic                   grant_valid;

    // Round-Robin 状态
    logic [NUM_SOURCES-1:0] last_grant_q;

    // Round-robin仲裁 (支持任意数量的源)
    // 从last_grant的下一个位置开始扫描，找到第一个有效的请求
    always_comb begin
        int last_idx;
        int idx;

        grant = '0;
        grant_valid = 1'b0;

        // 找到 last_grant_q 的位置
        last_idx = 0;
        for (int j = 0; j < NUM_SOURCES; j++) begin
            if (last_grant_q[j]) last_idx = j;
        end

        // 从 last_idx+1 开始轮询
        for (int i = 0; i < NUM_SOURCES; i++) begin
            idx = (last_idx + 1 + i) % NUM_SOURCES;
            if (src_valid[idx] && !grant_valid) begin
                grant[idx] = 1'b1;
                grant_valid = 1'b1;
            end
        end
    end

    // 输出
    always_comb begin
        dst_valid   = grant_valid;
        dst_data    = '0;
        dst_src_idx = '0;
        src_ready   = '0;

        for (int i = 0; i < NUM_SOURCES; i++) begin
            if (grant[i]) begin
                dst_data     = src_data[i];
                dst_src_idx  = i[$clog2(NUM_SOURCES)-1:0];
                src_ready[i] = dst_ready;
            end
        end
    end

    // 更新 last_grant
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            last_grant_q <= {{(NUM_SOURCES-1){1'b0}}, 1'b1};
        end else begin
            if (grant_valid && dst_ready) begin
                last_grant_q <= grant;
            end
        end
    end

endmodule
