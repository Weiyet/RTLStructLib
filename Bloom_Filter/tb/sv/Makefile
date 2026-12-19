DUT = bloom_filter
SIM_OPTS ?= ../../src/bloom_filter.sv
KEY_WIDTH ?= 32
INDEX_WIDTH ?= 6
PARAMETERS = KEY_WIDTH INDEX_WIDTH
SYNTH_PARAMETERS = $(PARAMETERS)
NETLIST_DEFINE = BLOOM_NETLIST

include ../../../Utils/tb/sv/Makefile
