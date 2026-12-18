DUT = reorder_buffer
SIM_OPTS ?= ../../src/reorder_buffer.sv
DEPTH ?= 8
DATA_WIDTH ?= 32
GEN_WIDTH ?= 4
PARAMETERS = DEPTH DATA_WIDTH GEN_WIDTH
SYNTH_PARAMETERS = $(PARAMETERS)
NETLIST_DEFINE = ROB_NETLIST

include ../../../Utils/tb/sv/Makefile
