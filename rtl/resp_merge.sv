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

    // 简单的2源轮询仲裁 (适用于 NUM_SOURCES=2)
    // 不使用 round-robin 状态机，使用固定优先级 + 轮换
    // 简化实现: 直接根据 src_valid 选择，优先级 0 > 1
    // 如果上次授权了 source 0，则这次优先 source 1
    always_comb begin
        grant = '0;
        grant_valid = 1'b0;

        // 简单固定优先级: 如果 last_grant_q[0]=1, 优先检查 source 1; 否则优先检查 source 0
        if (last_grant_q[0]) begin
            // 上次授权了 source 0, 这次优先 source 1
            if (src_valid[1]) begin
                grant[1] = 1'b1;
                grant_valid = 1'b1;
            end else if (src_valid[0]) begin
                grant[0] = 1'b1;
                grant_valid = 1'b1;
            end
        end else begin
            // 上次授权了 source 1 (或复位后默认), 这次优先 source 0
            if (src_valid[0]) begin
                grant[0] = 1'b1;
                grant_valid = 1'b1;
            end else if (src_valid[1]) begin
                grant[1] = 1'b1;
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
