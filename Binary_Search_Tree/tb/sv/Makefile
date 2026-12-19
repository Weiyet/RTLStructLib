DUT = binary_search_tree
SIM_OPTS ?= ../../src/binary_search_tree.sv
DEPTH ?= 8
KEY_WIDTH ?= 16
VALUE_WIDTH ?= 32
PARAMETERS = DEPTH KEY_WIDTH VALUE_WIDTH
SYNTH_PARAMETERS = $(PARAMETERS)
NETLIST_DEFINE = BST_NETLIST

include ../../../Utils/tb/sv/Makefile
