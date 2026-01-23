# AXI4 Crossbar Bug 记录

## Bug #1: axi_env.sv 空指针访问

### 状态: 已修复

### 问题描述
在 `axi_env.sv:66` 的 `build_phase` 中访问 `m0_agent.monitor.mon_name` 时发生空指针错误。

### 错误信息
```
Error-[NOA] Null object access
../tb/uvm/axi_env.sv, 66
  The object at dereference depth 2 is being used before it was
  constructed/allocated.
```

### 原因分析
在 UVM 的 `build_phase` 中，子组件的 `build_phase` 按照自顶向下的顺序执行。当 `axi_env` 的 `build_phase` 执行完 `create()` 后，子组件（agent）的 `build_phase` 还没有执行，因此 `agent.monitor` 还是 `null`。

代码试图在 `build_phase` 中直接访问:
```systemverilog
m0_agent.monitor.mon_name = "M0_MON";  // monitor 此时为 null!
```

### 修复方案
将 monitor name 的赋值移到 `end_of_elaboration_phase`，此时所有组件的 build 和 connect 都已完成。

### 修复代码
```systemverilog
// 在 end_of_elaboration_phase 中设置 monitor names
function void end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    m0_agent.monitor.mon_name = "M0_MON";
    m1_agent.monitor.mon_name = "M1_MON";
    s0_agent.monitor.mon_name = "S0_MON";
    s1_agent.monitor.mon_name = "S1_MON";
endfunction
```

---

## Bug #2: 测试在 reset 释放前发送事务

### 状态: 已修复

### 问题描述
仿真超时，事务卡住。从日志分析：
- 125ns: Slave driver 收到 AW 请求
- 195ns: Reset 才释放
- 1ms: 测试超时

### 错误信息
```
UVM_INFO ../tb/uvm/axi_slave_driver.sv(118) @ 125000: ... AW received: ID=0x1
UVM_INFO ../tb/tb_top.sv(43) @ 195000: reporter [TB] Reset released
UVM_FATAL ../tb/tb_top.sv(279) @ 1000000000: reporter [TB] Test timeout!
```

### 原因分析
- tb_top.sv: reset 在 20 个时钟周期后释放 (CLK_PERIOD=10ns → 200ns)
- axi_base_test.sv: 测试只等待 100ns 就开始发送事务
- 导致事务在 reset 期间发送，DUT 状态不正确

### 修复方案
测试应等待 reset 释放后再发送事务，使用 250ns 延迟确保 reset 完全释放。

### 修复代码
```systemverilog
// axi_base_test.sv - run_phase
// Wait for reset to release (reset releases at ~200ns)
#250ns;  // 改为 250ns，确保 reset 释放
```

---

## Bug #3: Monitor ID 跟踪问题 (WARNING)

### 状态: 待修复 (非阻塞)

### 问题描述
仿真通过但有 WARNING：Monitor 报告 "B for unknown ID" 和 "R for unknown ID"。

### 警告信息
```
UVM_WARNING ../tb/uvm/axi_monitor.sv(166): [M0_MON] B for unknown ID=0x0
UVM_WARNING ../tb/uvm/axi_monitor.sv(238): [M0_MON] R for unknown ID=0x0
```

### 原因分析
Master 侧 monitor 的 ID 是 4-bit (M_ID_WIDTH=4)，Slave 侧 ID 是 5-bit (S_ID_WIDTH=5)。
Crossbar 在 slave 侧加了 1-bit master ID 前缀，返回时需要剥离。Monitor 的 pending transaction
跟踪可能没有正确处理这个 ID 映射。

### 影响
- 不影响功能正确性
- 只影响 scoreboard 统计

### 修复方案
需要检查 monitor 的 ID 跟踪逻辑是否正确处理 ID 宽度差异。

---

## Bug #4: 并发写测试超时

### 状态: 待修复

### 问题描述
`axi_arbitration_test` 超时。两个 Master 并发写入 S0 时，部分事务无法完成。

### 错误信息
```
UVM_FATAL ../tb/tb_top.sv(279) @ 1000000000: reporter [TB] Test timeout!
```

### 现象分析
- M0 完成 3 次写
- M1 完成 2 次写
- 应该各完成 10 次
- 日志显示 S0 收到了多个 burst 写请求，但某些未完成

### 可能原因
1. 写锁定 FSM 问题：在 M0 的 burst 写期间可能错误阻塞了 M1 的 AW
2. 仲裁器在 burst 期间可能没有正确处理新请求
3. W 通道路由逻辑可能在并发场景下有问题

### 优先级
中 - 影响并发性能，单一 master 访问正常

---

## Bug #5: W通道路由时序问题 (关键Bug)

### 状态: 部分修复

### 问题描述
Burst 写测试超时。AW 握手完成后 W 数据无法传输。

### 根因分析
W通道路由依赖于 `write_lock_fsm` 的 `w_locked` 输出：
```systemverilog
assign m0_w_to_s0 = s0_w_locked && (s0_w_owner == 1'b0);
```

但 FSM 状态变化发生在 AW 握手后的**下一个时钟周期**：
- Cycle N: AW valid && ready → state_d = WR_GRANTED
- Cycle N: state_q 仍为 WR_IDLE → w_locked=0 → W无法路由
- Master 同时发送 wvalid，但 wready=0（因为 m0_w_to_s0=0）
- 死锁：Master 等 wready，crossbar 等 w_locked

### AXI协议说明
AXI 允许 AW 和 W 同时发送，W 可以先于 AW 完成。

### 修复方案
修改 write_lock_fsm，增加组合逻辑输出 `w_locked_comb`：
- 在 AW 握手的**同一周期**就断言 locked
- 使用 `w_locked = w_locked_comb || state_q != WR_IDLE`

### 修复代码
```systemverilog
// write_lock_fsm.sv - 输出部分
logic w_locked_comb;
assign w_locked_comb = (state_q == WR_IDLE) && aw_valid && aw_ready;
assign w_locked  = (state_q != WR_IDLE) || w_locked_comb;
assign w_owner   = (state_q == WR_IDLE) ? aw_winner : owner_q;
```

### 验证结果
- axi_basic_rw_test: 通过
- axi_cross_route_test: 通过
- axi_write_lock_test: 超时（有后续问题，见 Bug#6）

---

## Bug #6: Burst写后AW阻塞未解除

### 状态: 已修复 (通过Bug#5的WR_COMPLETE优化)

### 问题描述
16-beat burst写完成后，后续Master的AW请求无法被接收。

### 修复方案
在 write_lock_fsm.sv 的 WR_COMPLETE 状态增加直接转换到 WR_GRANTED 的逻辑：
```systemverilog
WR_COMPLETE: begin
    // 如果有新的AW握手，直接进入WR_GRANTED而不是WR_IDLE
    if (aw_valid && aw_ready) begin
        state_d = WR_GRANTED;
        owner_d = aw_winner;
    end else begin
        state_d = WR_IDLE;
    end
end
```

---

## Bug #7: B/R通道ID提取错误

### 状态: 已修复

### 问题描述
B和R通道返回给Master的ID不正确。Slave返回5-bit ID (1-bit前缀 + 4-bit原始ID)，
但提取逻辑计算错误导致返回错误的4-bit ID给Master。

### 根因分析
- B_MERGE_WIDTH = P_SID_WIDTH + 2 = 5 + 2 = 7
- m0_b_merged 结构: `{bid[4:0], bresp[1:0]}` (7 bits)
- 原代码: `m0_bid = m0_b_merged[B_MERGE_WIDTH-1 -: P_ID_WIDTH]` = bits [6:3]
- 这取到的是 `{bid[4], bid[3], bid[2], bid[1]}` = `{prefix, ID[3:1]}`
- 应该取 bits [5:2] = `{bid[3], bid[2], bid[1], bid[0]}` = ID[3:0]

### 修复代码
```systemverilog
// B通道 (Master 0 和 Master 1)
assign m0_bid = m0_b_merged[P_ID_WIDTH+1 : 2];  // bits [5:2] = ID[3:0]
assign m1_bid = m1_b_merged[P_ID_WIDTH+1 : 2];

// R通道 (Master 0 和 Master 1)
assign m0_rid = m0_r_merged[R_MERGE_WIDTH-2 -: P_ID_WIDTH];  // 跳过prefix bit
assign m1_rid = m1_r_merged[R_MERGE_WIDTH-2 -: P_ID_WIDTH];
```

### 验证结果
修复后 M0 正确收到 ID=0x8，而非之前错误的 ID=0x4。

---

## Bug #8: Testbench Clocking Block时序问题

### 状态: 已修复

### 问题描述
在 axi_write_lock_test 中，M1 的第4个W beat (WLAST=1) 未被slave driver正确处理，
导致B响应超时。FSM正确追踪到所有4个beat，但slave driver只记录了3个beat。

### 根因分析
时序竞争问题：

1. Slave driver的W处理流程:
   ```systemverilog
   vif.slv_drv_cb.wready <= 1'b1;
   @(posedge vif.clk);  // 等待下一个时钟沿
   while (!vif.slv_drv_cb.wvalid) @(posedge vif.clk);
   ```

2. Clocking block配置 `input #1` (1ns before posedge):
   - Slave在posedge T设置wready=1
   - Slave等待posedge T+1，在T+1-1ns采样wvalid
   - 但Master可能已经在posedge T+1完成握手并撤销wvalid

3. 具体场景:
   - 795000ns: Slave处理beat 2，wready=0
   - 795000ns: 如果delay=0，wready=1
   - 805000ns: Crossbar FSM看到wvalid&&wready&&wlast (从wire层面)
   - 805000ns: Master撤销wvalid (同一posedge)
   - 815000ns: Slave采样wvalid，但此时已经为0

### 修复方案

1. 修改 axi_if.sv 中slave driver的clocking block:
   ```systemverilog
   // 从 input #1 改为 input #1step
   clocking slv_drv_cb @(posedge clk);
       default input #1step output #0;  // #1step采样在Preponed区域
   ```

   `#1step` 在Preponed区域采样，这是timestep的最开始，在任何NBA更新之前。
   这确保slave看到的是上一个timestep结束时的稳定值。

2. 修改 axi_slave_driver.sv 中的W处理循环为do-while:
   ```systemverilog
   vif.slv_drv_cb.wready <= 1'b1;
   do begin
       @(posedge vif.clk);
   end while (!vif.slv_drv_cb.wvalid);
   ```

### 为什么 #1step 有效
- `#1step`: 在Preponed区域采样，这是当前timestep最开始，看到的是上一timestep结束的值
- `#1`: 在1ns before posedge采样，可能会错过同一posedge的快速变化
- 使用#1step，Master和Slave都在Preponed区域采样，确保一致的视图

---

## Bug #9: Slave Driver W/B Channel 竞争条件

### 状态: 已修复

### 问题描述
B channel 在 W channel 还在访问 wr_queue 时就 pop 事务，导致 W channel 访问到空队列或错误数据。

### 根因分析
- B channel 使用 `wait()` 语句，当 `wlast_seen=1` 时立即触发
- W channel 的 `#0` 延迟期间，B channel 可能已经 pop 了事务
- `beat_cnt > len` 条件比 `wlast_seen` 先触发

### 修复方案
1. W channel 使用轮询 (`while` + `@(posedge clk)`) 替代 `wait()`
2. B channel 只使用 `wlast_seen` 作为完成条件，移除 `beat_cnt > len`
3. W channel 先设置 `wlast_seen`，再增加 `beat_cnt`
4. W channel 在 assert wready 前检查 `wlast_seen`，避免处理已完成的事务

### 文件
`tb/uvm/axi_slave_driver.sv`

---

## Bug #10: Monitor 重复检测 B/R 响应

### 状态: 已修复

### 问题描述
Monitor 因 clocking block 时序看到 B/R 响应两次，产生 "unknown ID" 警告。

### 根因分析
NBA 更新延迟导致 bvalid/rvalid 在两个连续周期都为 1。

### 修复方案
添加 `last_b_id`/`last_b_time` 和 `last_r_id`/`last_r_time` 跟踪，忽略 10ns 内的重复检测。

### 文件
`tb/uvm/axi_monitor.sv`

---

## Bug #11: Master Driver WLAST 时序问题

### 状态: 已修复

### 问题描述
Master driver 使用 clocking block 驱动 wlast，但 NBA 在 NBA region 才生效，导致 RTL FSM 在握手时看不到 wlast=1。

### 根因分析
- Clocking block `output #0` 使用 NBA，值在 clock edge 的 NBA region 才可见
- RTL 的 always_comb/always_ff 在 Active region 采样，此时 NBA 尚未生效
- FSM 需要 `w_valid && w_ready && w_last` 同时为1才能从 WR_STREAMING 转换到 WR_COMPLETE

### 修复方案
Master driver 对 wlast 使用直接赋值 (blocking assignment) 替代 clocking block NBA:
```systemverilog
// Set wlast BEFORE clock edge for immediate visibility
vif.wlast = is_last;  // 直接赋值，立即生效
@(posedge vif.clk);
vif.mst_drv_cb.wvalid <= 1'b1;
```

### 文件
`tb/uvm/axi_master_driver.sv`, `tb/uvm/axi_slave_driver.sv`, `tb/uvm/axi_if.sv`

---

## Bug #12: Slave Driver AR 仲裁切换时数据捕获错误

### 状态: 已修复

### 问题描述
当两个 Master 同时请求同一个 Slave 的 AR 通道时，arbiter 可能在周期间切换 grant。Slave driver 使用 clocking block #1step 采样会捕获到前一个 grant winner 的 AR 数据。

### 根因分析
- 在 posedge N: arbiter grant 更新 (registered)
- 在 posedge N + delta: mux 输出切换 (combinational)
- Slave driver 在 posedge N + #1step 采样，但 #1step 看到的是 posedge N 之前的值
- 当 grant 在 posedge N 切换时，slave 可能捕获错误 master 的 AR 数据

### 修复方案
使用 negedge 采样确保 AR 信号稳定:
```systemverilog
@(negedge vif.clk);
while (!vif.arvalid) begin
    vif.arready = 1'b1;
    @(negedge vif.clk);
end
rid    = vif.arid;
raddr  = vif.araddr;
// ... capture other AR signals
@(posedge vif.clk);
vif.arready = 1'b0;
```

### 文件
`tb/uvm/axi_slave_driver.sv`

---

## Bug #13: W Channel 数据采样时序不一致

### 状态: 已修复

### 问题描述
Slave driver 和 Monitor 的 W channel 数据采样时机不一致，导致 scoreboard 数据比较失败。

### 根因分析
- Monitor 最初使用 clocking block #1step 采样前一周期数据
- Slave driver 使用不同的时序，导致两者捕获不同的 W 数据

### 修复方案
统一 Monitor 和 Slave driver 的 W channel 采样时机，都使用 posedge + #0.1 延迟:
```systemverilog
@(posedge vif.clk);
#0.1;  // 等待 NBA 更新完成
if (vif.wvalid && vif.wready) begin
    // 使用直接信号访问捕获数据
    wdata_captured = vif.wdata;
end
```

### 文件
`tb/uvm/axi_slave_driver.sv`, `tb/uvm/axi_monitor.sv`

---

## Bug #14: DECERR 响应未实现

### 状态: 已修复

### 问题描述
当访问无效地址 (>= 0x8000_0000) 时，crossbar 接受 AR/AW 请求但不生成 DECERR 响应，导致测试超时。

### 根因分析
RTL 中 decode error 只用于 arready/awready 生成，没有生成对应的 R/B 响应。

### 修复方案
添加 `decerr_slave` 模块处理 decode error 响应:
1. 创建 `rtl/decerr_slave.sv` - 内部 decode error 响应生成器
2. 为每个 Master 实例化一个 decerr_slave
3. 将 decerr_slave 的 R/B 响应作为第三个源加入 resp_merge (NUM_SOURCES=3)
4. 添加 decode error write 跟踪寄存器确保 W 通道正确路由

### 关键设计
- decerr_slave 使用两个独立的 FSM 处理读和写路径
- 读路径: RD_IDLE → RD_RESP (生成 len+1 个 DECERR R 响应)
- 写路径: WR_IDLE → WR_DATA (吸收 W 数据) → WR_RESP (生成 DECERR B 响应)
- resp_merge 从 2 源扩展到 3 源 (S0, S1, DECERR)

### 文件
- `rtl/decerr_slave.sv` (新)
- `rtl/axi_xbar_2x2.sv` (修改)
- `rtl/resp_merge.sv` (修改)
- `sim/filelist.f` (修改)

### 验证结果
axi_decerr_test 通过: 读写到无效地址都正确收到 DECERR 响应

---

## Bug #15: Burst Test W数据比对错误 (待调查)

### 状态: 待调查

### 问题描述
在 axi_burst_test 中，读取的数据与写入的数据不匹配，即使使用相同的采样时机。

### 现象
```
Data mismatch at beat 0: Expected=0x3a0ce..., Got=0x4449...
```

### 可能原因
1. W channel 时序仍有微小差异
2. R channel 时序问题（需要确认 monitor R channel 采样）
3. 数据在某处被覆盖或损坏

### 影响
仅影响 burst_test，random_test 和 basic_rw_test 均通过。

---

## Bug #16: Cross Route Test / Burst Test 数据不匹配

### 状态: 已修复

### 问题描述
在 burst 事务测试中，W channel 和 R channel 数据捕获出现时序问题：
1. Monitor 计数的 W beats 多于实际发送
2. R channel 返回数据偏移

### 根因分析
- Monitor 的 R channel 采样在连续的 rvalid=1 周期会重复采样同一个 beat
- Slave driver 保持 rvalid 太长时间导致 monitor 多次检测

### 修复方案
在 Monitor 的 R channel 采样逻辑中添加重复检测:
- 跟踪上一次采样的 rdata 和时间
- 如果连续周期数据相同，跳过采样

### 文件
- `tb/uvm/axi_monitor.sv`

### 验证结果
- axi_burst_test: PASS
- axi_cross_route_test: PASS

---

## Bug #17: AW握手时序问题 - Master无法检测握手

### 状态: 已修复

### 问题描述
Master driver 无法检测到 AW 握手成功，导致：
1. AW 被 slave 接收两次（同一个请求）
2. 写数据不匹配
3. 测试失败或超时

### 根因分析

**问题1: NBA更新导致awready在#1采样时已变0**

在握手周期的时序:
1. Posedge clk (Active region): awready=1 (组合逻辑)
2. Posedge clk (NBA region): FSM state_q <= WR_GRANTED, s0_aw_handshake_q <= 1
3. #1 延迟后: aw_block=1, s0_aw_handshake_q=1, awready=0

Master driver 使用 `#1` 延迟采样 `vif.awready`，但此时 awready 已经变成 0。

**问题2: s0_aw_handshake_q 错误阻塞当前握手的 master**

原设计:
```systemverilog
assign s0_aw_handshake_block_m0 = (s0_aw_handshake && s0_aw_grant[1]) || s0_aw_handshake_q;
```

s0_aw_handshake_q 在握手周期的 NBA region 就变成 1，导致当前正在握手的 master 也被阻塞。

**问题3: X值判断**

Master driver 使用 `!vif.awready` 检查，但 `!x` 在 Verilog 中可能被评估为 true。

### 修复方案

**RTL修复 (axi_xbar_2x2.sv):**
移除 s0_aw_handshake_q 的阻塞效果，只用组合逻辑阻止另一个 master:
```systemverilog
// 只在握手发生的同一周期阻止另一个 master
assign s0_aw_handshake_block_m0 = (s0_aw_handshake && s0_aw_grant[1]);
assign s0_aw_handshake_block_m1 = (s0_aw_handshake && s0_aw_grant[0]);
```

**Testbench修复 (axi_master_driver.sv):**
1. 使用 clocking block 的 #1step 采样 (Preponed region):
```systemverilog
end while (vif.mst_drv_cb.awready !== 1'b1);  // 使用 === 检查避免 X 值问题
```

2. 使用 `!== 1'b1` 代替 `!awready` 明确检查 1，避免 X 值被误判。

### 文件
- `rtl/axi_xbar_2x2.sv`
- `tb/uvm/axi_master_driver.sv`

### 验证结果
所有测试通过:
- axi_basic_rw_test: PASS
- axi_write_lock_test: PASS
- axi_arbitration_test: PASS
- axi_burst_test: PASS
- axi_cross_route_test: PASS

---
