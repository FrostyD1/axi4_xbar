// ============================================================================
// decerr_slave.sv - Internal Decode Error Slave
// ============================================================================
// Generates DECERR responses for transactions targeting invalid addresses.
// Reference: Based on concepts from open-source AXI implementations like
// PULP platform, Intel interconnect error slave, etc.
// ============================================================================

module decerr_slave #(
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ADDR_WIDTH = 32
)(
    input  logic                     clk,
    input  logic                     rst_n,

    // AR channel (decode error read request)
    input  logic                     ar_valid,
    output logic                     ar_ready,
    input  logic [ID_WIDTH-1:0]      ar_id,
    input  logic [7:0]               ar_len,

    // R channel (decode error read response)
    output logic                     r_valid,
    input  logic                     r_ready,
    output logic [ID_WIDTH-1:0]      r_id,
    output logic [DATA_WIDTH-1:0]    r_data,
    output logic [1:0]               r_resp,
    output logic                     r_last,

    // AW channel (decode error write request)
    input  logic                     aw_valid,
    output logic                     aw_ready,
    input  logic [ID_WIDTH-1:0]      aw_id,

    // W channel (absorb write data)
    input  logic                     w_valid,
    output logic                     w_ready,
    input  logic                     w_last,

    // B channel (decode error write response)
    output logic                     b_valid,
    input  logic                     b_ready,
    output logic [ID_WIDTH-1:0]      b_id,
    output logic [1:0]               b_resp
);

    // DECERR response code
    localparam logic [1:0] RESP_DECERR = 2'b11;

    // Error data pattern (similar to PULP's 0xBADCAB1E approach)
    localparam logic [DATA_WIDTH-1:0] DECERR_DATA = {DATA_WIDTH{1'b0}};

    // ========================================================================
    // Read Path State Machine
    // ========================================================================
    typedef enum logic [1:0] {
        RD_IDLE,
        RD_RESP
    } rd_state_e;

    rd_state_e rd_state_q, rd_state_d;
    logic [ID_WIDTH-1:0] rd_id_q, rd_id_d;
    logic [7:0] rd_len_q, rd_len_d;
    logic [7:0] rd_cnt_q, rd_cnt_d;

    always_comb begin
        rd_state_d = rd_state_q;
        rd_id_d    = rd_id_q;
        rd_len_d   = rd_len_q;
        rd_cnt_d   = rd_cnt_q;

        ar_ready   = 1'b0;
        r_valid    = 1'b0;
        r_id       = rd_id_q;
        r_data     = DECERR_DATA;
        r_resp     = RESP_DECERR;
        r_last     = 1'b0;

        case (rd_state_q)
            RD_IDLE: begin
                ar_ready = 1'b1;
                if (ar_valid) begin
                    rd_id_d    = ar_id;
                    rd_len_d   = ar_len;
                    rd_cnt_d   = '0;
                    rd_state_d = RD_RESP;
                end
            end

            RD_RESP: begin
                r_valid = 1'b1;
                r_last  = (rd_cnt_q == rd_len_q);

                if (r_ready) begin
                    if (rd_cnt_q == rd_len_q) begin
                        rd_state_d = RD_IDLE;
                    end else begin
                        rd_cnt_d = rd_cnt_q + 1'b1;
                    end
                end
            end

            default: rd_state_d = RD_IDLE;
        endcase
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rd_state_q <= RD_IDLE;
            rd_id_q    <= '0;
            rd_len_q   <= '0;
            rd_cnt_q   <= '0;
        end else begin
            rd_state_q <= rd_state_d;
            rd_id_q    <= rd_id_d;
            rd_len_q   <= rd_len_d;
            rd_cnt_q   <= rd_cnt_d;
        end
    end

    // ========================================================================
    // Write Path State Machine
    // ========================================================================
    typedef enum logic [1:0] {
        WR_IDLE,
        WR_DATA,
        WR_RESP
    } wr_state_e;

    wr_state_e wr_state_q, wr_state_d;
    logic [ID_WIDTH-1:0] wr_id_q, wr_id_d;

    always_comb begin
        wr_state_d = wr_state_q;
        wr_id_d    = wr_id_q;

        aw_ready   = 1'b0;
        w_ready    = 1'b0;
        b_valid    = 1'b0;
        b_id       = wr_id_q;
        b_resp     = RESP_DECERR;

        case (wr_state_q)
            WR_IDLE: begin
                aw_ready = 1'b1;
                if (aw_valid) begin
                    wr_id_d    = aw_id;
                    wr_state_d = WR_DATA;
                end
            end

            WR_DATA: begin
                // Absorb all write data until wlast
                w_ready = 1'b1;
                if (w_valid && w_last) begin
                    wr_state_d = WR_RESP;
                end
            end

            WR_RESP: begin
                b_valid = 1'b1;
                if (b_ready) begin
                    wr_state_d = WR_IDLE;
                end
            end

            default: wr_state_d = WR_IDLE;
        endcase
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_state_q <= WR_IDLE;
            wr_id_q    <= '0;
        end else begin
            wr_state_q <= wr_state_d;
            wr_id_q    <= wr_id_d;
        end
    end

endmodule
