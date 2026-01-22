#!/bin/bash
# ============================================================================
# run_questa.sh - AXI4 Crossbar Simulation Script (Questa/ModelSim)
# ============================================================================

# Default test
TEST=${1:-axi_basic_rw_test}
SEED=${2:-0}

# Create work library
vlib work

# Compile RTL
vlog -sv +incdir+../rtl ../rtl/axi_xbar_pkg.sv
vlog -sv +incdir+../rtl ../rtl/addr_decode.sv
vlog -sv +incdir+../rtl ../rtl/arbiter_rr.sv
vlog -sv +incdir+../rtl ../rtl/write_lock_fsm.sv
vlog -sv +incdir+../rtl ../rtl/id_remap.sv
vlog -sv +incdir+../rtl ../rtl/skid_buffer.sv
vlog -sv +incdir+../rtl ../rtl/fifo_sync.sv
vlog -sv +incdir+../rtl ../rtl/resp_merge.sv
vlog -sv +incdir+../rtl ../rtl/axi_xbar_2x2.sv

# Compile UVM TB
vlog -sv +incdir+../tb/uvm +incdir+../tb/tests ../tb/uvm/axi_if.sv
vlog -sv +incdir+../tb/uvm +incdir+../tb/tests ../tb/uvm/axi_uvm_pkg.sv
vlog -sv +incdir+../tb/uvm +incdir+../tb/tests ../tb/tb_top.sv

# Run simulation
vsim -c -do "run -all; quit" \
     +UVM_TESTNAME=$TEST \
     +UVM_VERBOSITY=UVM_MEDIUM \
     -sv_seed $SEED \
     work.tb_top \
     -l sim_${TEST}.log
