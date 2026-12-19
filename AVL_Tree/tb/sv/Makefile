DUT = avl_tree
SIM_OPTS ?= ../../src/avl_tree.sv
DEPTH ?= 8
KEY_WIDTH ?= 16
VALUE_WIDTH ?= 32
PARAMETERS = DEPTH KEY_WIDTH VALUE_WIDTH
SYNTH_PARAMETERS = $(PARAMETERS)
TB_SOURCES = ../../../Binary_Search_Tree/tb/sv/tb.sv
COMPILE_ARGS += -DTREE_DUT=avl_tree -Ptb.CYCLES_PER_NODE=9
NETLIST_DEFINE = BST_NETLIST

include ../../../Utils/tb/sv/Makefile
