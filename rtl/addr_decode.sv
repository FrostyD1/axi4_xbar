// ============================================================================
// addr_decode.sv - 地址译码模块
// ============================================================================

module addr_decode
    import axi_xbar_pkg::*;
#(
    parameter int unsigned P_ADDR_WIDTH = ADDR_WIDTH
)(
    input  logic [P_ADDR_WIDTH-1:0]     addr,
    output logic                        sel_s0,
    output logic                        sel_s1,
    output logic                        decode_err
);

    // 地址匹配逻辑
    // 匹配规则: (addr & ~mask) == base
    // 例: base=0x4000_0000, mask=0x3FFF_FFFF
    //     地址0x4000_1234: (0x4000_1234 & 0xC000_0000) = 0x4000_0000 == base ✓
    
    always_comb begin
        sel_s0 = ((addr & ~S0_ADDR_MASK) == S0_BASE_ADDR);
        sel_s1 = ((addr & ~S1_ADDR_MASK) == S1_BASE_ADDR);
        
        // 无匹配则decode error
        decode_err = ~(sel_s0 | sel_s1);
    end

endmodule
