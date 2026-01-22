// ============================================================================
// axi_seq_item.sv - AXI4 Transaction Item
// ============================================================================

class axi_seq_item #(
    parameter int unsigned ADDR_WIDTH = 32,
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 4,
    parameter int unsigned STRB_WIDTH = DATA_WIDTH / 8
) extends uvm_sequence_item;

    // ========================================================================
    // Transaction Type
    // ========================================================================
    typedef enum {AXI_READ, AXI_WRITE} axi_txn_type_e;

    // ========================================================================
    // Randomizable Fields
    // ========================================================================
    rand axi_txn_type_e             txn_type;

    // Address Channel
    rand bit [ID_WIDTH-1:0]         id;
    rand bit [ADDR_WIDTH-1:0]       addr;
    rand bit [7:0]                  len;        // 0-255 -> 1-256 beats
    rand bit [2:0]                  size;       // 2^size bytes per beat
    rand bit [1:0]                  burst;      // FIXED/INCR/WRAP
    rand bit                        lock;
    rand bit [3:0]                  cache;
    rand bit [2:0]                  prot;
    rand bit [3:0]                  qos;
    rand bit [3:0]                  region;

    // Write Data (动态数组, 长度 = len + 1)
    rand bit [DATA_WIDTH-1:0]       wdata[];
    rand bit [STRB_WIDTH-1:0]       wstrb[];

    // Response
    bit [1:0]                       resp;       // 非随机, 由slave返回
    bit [DATA_WIDTH-1:0]            rdata[];    // 读数据

    // ========================================================================
    // Constraints
    // ========================================================================

    // Size不能超过数据总线宽度
    constraint c_valid_size {
        size <= $clog2(STRB_WIDTH);
    }

    // Burst类型约束
    constraint c_valid_burst {
        burst inside {2'b00, 2'b01, 2'b10};  // FIXED, INCR, WRAP
    }

    // WRAP burst长度必须是2/4/8/16
    constraint c_wrap_len {
        (burst == 2'b10) -> len inside {1, 3, 7, 15};
    }

    // 4KB边界约束 (INCR burst)
    constraint c_4kb_boundary {
        (burst == 2'b01) -> ((addr[11:0] + ((len + 1) << size)) <= 13'h1000);
    }

    // 写数据数组长度
    constraint c_wdata_len {
        wdata.size() == len + 1;
        wstrb.size() == len + 1;
    }

    // 默认约束: 常用场景
    constraint c_default {
        soft burst == 2'b01;     // INCR
        soft len   <= 15;        // 短burst
        soft lock  == 1'b0;
        soft cache == 4'b0000;
        soft prot  == 3'b000;
        soft qos   == 4'b0000;
        soft region == 4'b0000;
    }

    // WSTRB约束: 全部有效
    constraint c_wstrb_valid {
        foreach (wstrb[i]) {
            soft wstrb[i] == {STRB_WIDTH{1'b1}};
        }
    }

    // ========================================================================
    // UVM Macros
    // ========================================================================
    `uvm_object_param_utils_begin(axi_seq_item#(ADDR_WIDTH, DATA_WIDTH, ID_WIDTH, STRB_WIDTH))
        `uvm_field_enum(axi_txn_type_e, txn_type, UVM_ALL_ON)
        `uvm_field_int(id,      UVM_ALL_ON)
        `uvm_field_int(addr,    UVM_ALL_ON)
        `uvm_field_int(len,     UVM_ALL_ON)
        `uvm_field_int(size,    UVM_ALL_ON)
        `uvm_field_int(burst,   UVM_ALL_ON)
        `uvm_field_int(lock,    UVM_ALL_ON)
        `uvm_field_int(cache,   UVM_ALL_ON)
        `uvm_field_int(prot,    UVM_ALL_ON)
        `uvm_field_int(qos,     UVM_ALL_ON)
        `uvm_field_int(region,  UVM_ALL_ON)
        `uvm_field_array_int(wdata, UVM_ALL_ON)
        `uvm_field_array_int(wstrb, UVM_ALL_ON)
        `uvm_field_int(resp,    UVM_ALL_ON)
        `uvm_field_array_int(rdata, UVM_ALL_ON)
    `uvm_object_utils_end

    // ========================================================================
    // Constructor
    // ========================================================================
    function new(string name = "axi_seq_item");
        super.new(name);
    endfunction

    // ========================================================================
    // Post Randomize
    // ========================================================================
    function void post_randomize();
        // 初始化读数据数组
        rdata = new[len + 1];
    endfunction

    // ========================================================================
    // Helper Functions
    // ========================================================================

    // 计算burst传输的总字节数
    function int unsigned get_total_bytes();
        return (len + 1) * (1 << size);
    endfunction

    // 获取burst类型字符串
    function string get_burst_str();
        case (burst)
            2'b00:   return "FIXED";
            2'b01:   return "INCR";
            2'b10:   return "WRAP";
            default: return "RESERVED";
        endcase
    endfunction

    // 获取响应类型字符串
    function string get_resp_str();
        case (resp)
            2'b00:   return "OKAY";
            2'b01:   return "EXOKAY";
            2'b10:   return "SLVERR";
            2'b11:   return "DECERR";
            default: return "UNKNOWN";
        endcase
    endfunction

    // 打印transaction信息
    function string convert2string();
        string s;
        s = $sformatf("\n========== AXI Transaction ==========\n");
        s = {s, $sformatf("  Type:   %s\n", txn_type.name())};
        s = {s, $sformatf("  ID:     0x%0h\n", id)};
        s = {s, $sformatf("  Addr:   0x%08h\n", addr)};
        s = {s, $sformatf("  Len:    %0d (beats=%0d)\n", len, len+1)};
        s = {s, $sformatf("  Size:   %0d (bytes=%0d)\n", size, 1<<size)};
        s = {s, $sformatf("  Burst:  %s\n", get_burst_str())};
        if (txn_type == AXI_WRITE) begin
            s = {s, $sformatf("  WData[0]: 0x%016h\n", wdata[0])};
        end
        s = {s, $sformatf("  Resp:   %s\n", get_resp_str())};
        s = {s, "======================================\n"};
        return s;
    endfunction

endclass
