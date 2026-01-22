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
