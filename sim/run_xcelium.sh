#!/bin/bash
# ============================================================================
# run_xcelium.sh - AXI4 Crossbar Simulation Script (Xcelium/Cadence)
# ============================================================================

# Default test
TEST=${1:-axi_basic_rw_test}
SEED=${2:-random}

# Run with xrun (single step compile + run)
xrun -64bit -sv -uvm \
     -timescale 1ns/1ps \
     +incdir+../rtl \
     +incdir+../tb/uvm \
     +incdir+../tb/tests \
     -f filelist.f \
     +UVM_TESTNAME=$TEST \
     +UVM_VERBOSITY=UVM_MEDIUM \
     -svseed $SEED \
     -access +rwc \
     -l sim_${TEST}.log
