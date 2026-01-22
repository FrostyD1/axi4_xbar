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

    // Round-Robin 仲裁逻辑
    always_comb begin
        grant = '0;
        grant_valid = 1'b0;
        
        // 优先检查从last_grant之后的请求
        for (int i = 0; i < NUM_SOURCES; i++) begin
            int idx;
            idx = (i + 1) % NUM_SOURCES;  // 从last_grant下一位开始
            for (int j = 0; j < NUM_SOURCES; j++) begin
                if (last_grant_q[j]) idx = (j + i + 1) % NUM_SOURCES;
            end
            if (src_valid[idx] && !grant_valid) begin
                grant[idx]  = 1'b1;
                grant_valid = 1'b1;
            end
        end
        
        // 简化: 固定优先级作为备选
        if (!grant_valid) begin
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
