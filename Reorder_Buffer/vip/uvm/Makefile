DEPTH ?= 8
DATA_WIDTH ?= 32
GEN_WIDTH ?= 4
TEST ?= rob_vip_test
VERILATOR_FLAGS ?= --timescale 1ns/1ps --output-groups 16
DEFINES += +define+ROB_DEPTH=$(DEPTH) +define+ROB_DATA_WIDTH=$(DATA_WIDTH) +define+ROB_GEN_WIDTH=$(GEN_WIDTH)
CHECK_LOG = python3 ../../../Utils/vip/check_uvm_log.py

include ../../../Utils/vip/Makefile
