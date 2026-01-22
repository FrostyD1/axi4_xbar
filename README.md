# AXI4 2×2 Crossbar

## 项目概述

这是一个完整的 AXI4 2×2 Crossbar 实现，包含：
- 可综合的 RTL 代码 (Vivado 兼容)
- 完整的 UVM 验证环境

## 目录结构

```
axi4_xbar/
├── rtl/                    # RTL 源码
│   ├── axi_xbar_pkg.sv     # 参数与类型定义
│   ├── addr_decode.sv      # 地址译码
│   ├── arbiter_rr.sv       # Round-Robin 仲裁器
│   ├── write_lock_fsm.sv   # 写锁定状态机
│   ├── id_remap.sv         # ID 改写
│   ├── skid_buffer.sv      # Skid 缓冲
│   ├── fifo_sync.sv        # 同步 FIFO
│   ├── resp_merge.sv       # 响应合并
│   └── axi_xbar_2x2.sv     # 顶层模块
│
├── tb/                     # 测试平台
│   ├── uvm/                # UVM 组件
│   │   ├── axi_if.sv       # AXI 接口
│   │   ├── axi_seq_item.sv # Transaction
│   │   ├── axi_sequencer.sv
│   │   ├── axi_master_driver.sv
│   │   ├── axi_slave_driver.sv
│   │   ├── axi_monitor.sv
│   │   ├── axi_master_agent.sv
│   │   ├── axi_slave_agent.sv
│   │   ├── axi_scoreboard.sv
│   │   ├── axi_coverage.sv
│   │   ├── axi_env.sv
│   │   ├── axi_sequences.sv
│   │   └── axi_uvm_pkg.sv
│   ├── tests/              # 测试用例
│   │   ├── axi_base_test.sv
│   │   └── axi_tests.sv
│   └── tb_top.sv           # 顶层 Testbench
│
└── sim/                    # 仿真脚本
    ├── Makefile
    ├── filelist.f
    ├── run_vcs.sh
    ├── run_questa.sh
    └── run_xcelium.sh
```

## 特性

### RTL 特性
- 2 Master × 2 Slave 全连接
- 支持 AXI4 完整协议
- 可参数化配置 (地址宽度、数据宽度、ID 宽度)
- Round-Robin 仲裁
- 写通道锁定机制 (W 通道无 ID)
- 响应合并仲裁

### 地址映射
| Slave | 地址范围 |
|-------|----------|
| S0    | 0x0000_0000 - 0x3FFF_FFFF (1GB) |
| S1    | 0x4000_0000 - 0x7FFF_FFFF (1GB) |

### UVM 验证特性
- 参数化 Agent
- Memory Model Slave
- 自检 Scoreboard
- 功能覆盖收集
- 多种测试场景

## 测试用例

| 测试名 | 描述 |
|--------|------|
| axi_basic_rw_test | 基本读写测试 |
| axi_cross_route_test | 交叉路由测试 |
| axi_arbitration_test | 仲裁竞争测试 |
| axi_burst_test | Burst 传输测试 |
| axi_write_lock_test | 写锁定测试 |
| axi_resp_merge_test | 响应合并测试 |
| axi_random_test | 随机压力测试 |
| axi_regression_test | 完整回归测试 |

## 运行仿真

### VCS
```bash
cd sim
make vcs TEST=axi_basic_rw_test
```

### Questa/ModelSim
```bash
cd sim
make questa TEST=axi_basic_rw_test
```

### Xcelium
```bash
cd sim
make xcelium TEST=axi_basic_rw_test
```

### 完整回归
```bash
cd sim
make regression
```

## 参数配置

在 `axi_xbar_pkg.sv` 中修改：

```systemverilog
parameter int unsigned ADDR_WIDTH = 32;   // 地址宽度
parameter int unsigned DATA_WIDTH = 64;   // 数据宽度
parameter int unsigned ID_WIDTH   = 4;    // Master ID 宽度
```

## Vivado 综合

RTL 代码完全兼容 Vivado 2019.1+，可直接综合：

```tcl
# 在 Vivado Tcl Console
read_verilog -sv rtl/*.sv
synth_design -top axi_xbar_2x2 -part xc7k325tffg900-2
```

## 已知限制

1. 当前不支持 DECERR 响应生成 (地址译码错误)
2. 不支持 AXI4 exclusive access (LOCK)
3. 不支持 QoS 仲裁

## 作者

d - IC Design Graduate Student

## License

MIT License
