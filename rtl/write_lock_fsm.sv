// ============================================================================
// write_lock_fsm.sv - 写通道锁定状态机 (每Slave一个)
// ============================================================================

module write_lock_fsm
    import axi_xbar_pkg::*;
(
    input  logic            clk,
    input  logic            rst_n,

    // AW 仲裁结果
    input  logic            aw_valid,         // AW请求有效
    input  logic            aw_ready,         // AW被接受
    input  logic            aw_winner,        // 获胜者: 0=M0, 1=M1

    // W 通道握手
    input  logic            w_valid,
    input  logic            w_ready,
    input  logic            w_last,

    // 输出
    output logic            w_locked,         // 当前是否锁定
    output logic            w_owner,          // 锁定归属: 0=M0, 1=M1
    output logic            aw_block,         // 阻塞新AW请求
    output logic            aw_handshake,     // 当前cycle有AW握手发生 (Bug #17 fix)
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
                if (aw_valid && aw_ready) begin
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
                // 检查是否有新的AW握手 (在aw_block解除的这一拍)
                // 如果有，直接进入WR_GRANTED而不是WR_IDLE
                if (aw_valid && aw_ready) begin
                    state_d = WR_GRANTED;
                    owner_d = aw_winner;
                end else begin
                    state_d = WR_IDLE;
                end
            end

            default: state_d = WR_IDLE;
        endcase
    end

    // 输出
    // w_locked 需要在 AW 握手的同一周期就生效（组合逻辑）
    // 否则 Master 并发发送的 W 数据无法路由
    logic w_locked_comb;
    assign w_locked_comb = (state_q == WR_IDLE) && aw_valid && aw_ready;
    assign w_locked  = (state_q != WR_IDLE) || w_locked_comb;

    // w_owner 也需要在 AW 握手时立即可用
    assign w_owner   = (state_q == WR_IDLE) ? aw_winner : owner_q;

    assign aw_block  = (state_q == WR_GRANTED) || (state_q == WR_STREAMING);

    // aw_handshake: 当前cycle有AW握手发生 (用于阻止其他Master在同一cycle获得awready)
    // Bug #17 fix: 这是一个组合输出，在握手发生的同一cycle生效
    assign aw_handshake = (state_q == WR_IDLE) && aw_valid && aw_ready;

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
