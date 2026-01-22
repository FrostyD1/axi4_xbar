# ============================================================================
# Makefile - AXI4 Crossbar Simulation Makefile
# ============================================================================

# Simulator selection
SIM ?= vcs
# Options: vcs, questa, xcelium, verilator

# Test selection
TEST ?= axi_basic_rw_test
SEED ?= random

# Directories
RTL_DIR   = ../rtl
TB_DIR    = ../tb
UVM_DIR   = ../tb/uvm
TEST_DIR  = ../tb/tests

# RTL Files
RTL_FILES = \
    $(RTL_DIR)/axi_xbar_pkg.sv \
    $(RTL_DIR)/addr_decode.sv \
    $(RTL_DIR)/arbiter_rr.sv \
    $(RTL_DIR)/write_lock_fsm.sv \
    $(RTL_DIR)/id_remap.sv \
    $(RTL_DIR)/skid_buffer.sv \
    $(RTL_DIR)/fifo_sync.sv \
    $(RTL_DIR)/resp_merge.sv \
    $(RTL_DIR)/axi_xbar_2x2.sv

# TB Files
TB_FILES = \
    $(UVM_DIR)/axi_if.sv \
    $(UVM_DIR)/axi_uvm_pkg.sv \
    $(TB_DIR)/tb_top.sv

# All tests
TESTS = \
    axi_basic_rw_test \
    axi_cross_route_test \
    axi_arbitration_test \
    axi_burst_test \
    axi_write_lock_test \
    axi_resp_merge_test \
    axi_random_test \
    axi_regression_test

# ============================================================================
# VCS
# ============================================================================
vcs: compile_vcs run_vcs

compile_vcs:
	vcs -full64 -sverilog -timescale=1ns/1ps \
	    -ntb_opts uvm-1.2 \
	    +incdir+$(RTL_DIR) \
	    +incdir+$(UVM_DIR) \
	    +incdir+$(TEST_DIR) \
	    $(RTL_FILES) $(TB_FILES) \
	    -l compile.log \
	    -o simv

run_vcs:
	./simv +UVM_TESTNAME=$(TEST) +UVM_VERBOSITY=UVM_MEDIUM \
	       +ntb_random_seed=$(SEED) \
	       -l sim_$(TEST).log

# ============================================================================
# Questa/ModelSim
# ============================================================================
questa: compile_questa run_questa

compile_questa:
	vlib work
	vlog -sv +incdir+$(RTL_DIR) +incdir+$(UVM_DIR) +incdir+$(TEST_DIR) \
	     $(RTL_FILES) $(TB_FILES)

run_questa:
	vsim -c -do "run -all; quit" \
	     +UVM_TESTNAME=$(TEST) \
	     +UVM_VERBOSITY=UVM_MEDIUM \
	     -sv_seed $(SEED) \
	     work.tb_top \
	     -l sim_$(TEST).log

# ============================================================================
# Xcelium
# ============================================================================
xcelium:
	xrun -64bit -sv -uvm \
	     -timescale 1ns/1ps \
	     +incdir+$(RTL_DIR) \
	     +incdir+$(UVM_DIR) \
	     +incdir+$(TEST_DIR) \
	     $(RTL_FILES) $(TB_FILES) \
	     +UVM_TESTNAME=$(TEST) \
	     +UVM_VERBOSITY=UVM_MEDIUM \
	     -svseed $(SEED) \
	     -access +rwc \
	     -l sim_$(TEST).log

# ============================================================================
# Verilator (RTL lint only, no UVM)
# ============================================================================
verilator_lint:
	verilator --lint-only -Wall \
	          +incdir+$(RTL_DIR) \
	          -I$(RTL_DIR) \
	          $(RTL_FILES) \
	          --top-module axi_xbar_2x2

# ============================================================================
# Regression
# ============================================================================
regression:
	@echo "Running full regression..."
	@for test in $(TESTS); do \
	    echo "Running $$test..."; \
	    make $(SIM) TEST=$$test SEED=random; \
	done
	@echo "Regression complete!"

# ============================================================================
# Clean
# ============================================================================
clean:
	rm -rf simv simv.daidir csrc ucli.key
	rm -rf work transcript vsim.wlf
	rm -rf xcelium.d xrun.log xrun.history
	rm -rf *.log *.vcd *.fsdb
	rm -rf DVEfiles AN.DB

# ============================================================================
# Help
# ============================================================================
help:
	@echo "AXI4 Crossbar Simulation Makefile"
	@echo ""
	@echo "Usage:"
	@echo "  make vcs      TEST=<test> SEED=<seed>  - Run with VCS"
	@echo "  make questa   TEST=<test> SEED=<seed>  - Run with Questa"
	@echo "  make xcelium  TEST=<test> SEED=<seed>  - Run with Xcelium"
	@echo "  make regression                        - Run all tests"
	@echo "  make verilator_lint                    - Lint RTL with Verilator"
	@echo "  make clean                             - Clean all outputs"
	@echo ""
	@echo "Available tests:"
	@for test in $(TESTS); do echo "  - $$test"; done

.PHONY: vcs questa xcelium compile_vcs run_vcs compile_questa run_questa \
        regression verilator_lint clean help
