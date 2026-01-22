#!/bin/bash
# ============================================================================
# run_sim.sh - AXI4 Crossbar Simulation Script (VCS)
# ============================================================================

# Default test
TEST=${1:-axi_basic_rw_test}
SEED=${2:-random}

# VCS compile
vcs -full64 -sverilog -timescale=1ns/1ps \
    -ntb_opts uvm-1.2 \
    +incdir+../rtl \
    +incdir+../tb/uvm \
    +incdir+../tb/tests \
    -f filelist.f \
    -l compile.log \
    -o simv

# Run simulation
if [ -f simv ]; then
    ./simv +UVM_TESTNAME=$TEST +UVM_VERBOSITY=UVM_MEDIUM \
           +ntb_random_seed=$SEED \
           -l sim_${TEST}.log
else
    echo "Compilation failed!"
    exit 1
fi
