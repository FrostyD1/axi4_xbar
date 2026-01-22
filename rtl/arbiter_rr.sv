// ============================================================================
// arbiter_rr.sv - 参数化 Round-Robin 仲裁器
// ============================================================================

module arbiter_rr #(
    parameter int unsigned NUM_REQ = 2
)(
    input  logic                        clk,
    input  logic                        rst_n,

    // 请求与授权
    input  logic [NUM_REQ-1:0]          req,
    input  logic                        ready,        // 下游ready, 用于更新last_grant
    output logic [NUM_REQ-1:0]          grant,
    output logic                        grant_valid
);

    // 上一次授权位置 (用于轮询)
    logic [NUM_REQ-1:0] last_grant_q;
    logic [NUM_REQ-1:0] last_grant_d;

    // 掩码请求 (屏蔽掉上次及之前的请求者)
    logic [NUM_REQ-1:0] unmasked_grant;
    logic [NUM_REQ-1:0] masked_grant;

    // 简化的Round-Robin实现
    // 使用优先级编码器，但考虑上次授权位置
    always_comb begin
        // 简化实现: 使用固定优先级但轮转起点
        masked_grant = '0;
        unmasked_grant = '0;
        
        // 从last_grant下一位开始扫描
        for (int i = 0; i < NUM_REQ; i++) begin
            int idx;
            idx = 0;
            // 找到last_grant的位置
            for (int j = 0; j < NUM_REQ; j++) begin
                if (last_grant_q[j]) idx = (j + 1 + i) % NUM_REQ;
            end
            if (req[idx] && !masked_grant[idx]) begin
                masked_grant[idx] = 1'b1;
                break;
            end
        end
        
        // 如果masked没找到，使用固定优先级
        if (masked_grant == '0) begin
            for (int i = 0; i < NUM_REQ; i++) begin
                if (req[i]) begin
                    unmasked_grant[i] = 1'b1;
                    break;
                end
            end
        end
        
        // 选择
        if (|masked_grant) begin
            grant = masked_grant;
        end else begin
            grant = unmasked_grant;
        end
        
        grant_valid = |req;
    end

    // 更新 last_grant
    always_comb begin
        if (grant_valid && ready) begin
            last_grant_d = grant;
        end else begin
            last_grant_d = last_grant_q;
        end
    end

    // 寄存器
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            last_grant_q <= {{(NUM_REQ-1){1'b0}}, 1'b1};  // 初始指向0
        end else begin
            last_grant_q <= last_grant_d;
        end
    end

endmodule
