#!/bin/bash
export VCS_HOME=/export/SoftWare/Synopsys/vcs/T-2022.06
export PATH=$VCS_HOME/bin:$PATH
export LD_LIBRARY_PATH=$VCS_HOME/linux64/lib:$LD_LIBRARY_PATH

TEST=${1:-axi_write_lock_test}

vcs -full64 -sverilog -timescale=1ns/1ps \
    -ntb_opts uvm-1.2 \
    +incdir+../rtl +incdir+../tb/uvm \
    ../rtl/axi_xbar_pkg.sv \
    ../rtl/arbiter_rr.sv \
    ../rtl/resp_merge.sv \
    ../rtl/write_lock_fsm.sv \
    ../rtl/axi_xbar_2x2.sv \
    ../tb/uvm/axi_uvm_pkg.sv \
    ../tb/tb_top.sv \
    -o simv -l compile.log

if [ -f simv ]; then
    ./simv +UVM_TESTNAME=$TEST +UVM_VERBOSITY=UVM_MEDIUM -l sim_${TEST}.log
else
    echo "Compilation failed!"
    exit 1
fi
