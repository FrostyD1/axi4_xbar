// ============================================================================
// id_remap.sv - ID 改写与还原
// ============================================================================

module id_remap
    import axi_xbar_pkg::*;
#(
    parameter int unsigned P_ID_WIDTH_IN  = ID_WIDTH,
    parameter int unsigned P_ID_WIDTH_OUT = SLAVE_ID_WIDTH
)(
    // 发送方向: Master -> Slave (扩展ID)
    input  logic                         master_id,    // 0 or 1
    input  logic [P_ID_WIDTH_IN-1:0]     id_in,
    output logic [P_ID_WIDTH_OUT-1:0]    id_out,

    // 返回方向: Slave -> Master (还原ID)
    input  logic [P_ID_WIDTH_OUT-1:0]    id_return,
    output logic [P_ID_WIDTH_IN-1:0]     id_orig,
    output logic                         src_master
);

    // 发送: OUT_ID = {master_id, orig_id}
    assign id_out = {master_id, id_in};

    // 返回: 解析
    assign src_master = id_return[P_ID_WIDTH_OUT-1];
    assign id_orig    = id_return[P_ID_WIDTH_IN-1:0];

endmodule
