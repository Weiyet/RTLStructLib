KEY_WIDTH ?= 32
INDEX_WIDTH ?= 6
TEST ?= bloom_vip_test
VERILATOR_FLAGS ?= --timescale 1ns/1ps --output-groups 16
DEFINES += +define+BLOOM_KEY_WIDTH=$(KEY_WIDTH) +define+BLOOM_INDEX_WIDTH=$(INDEX_WIDTH)
CHECK_LOG = python3 ../../../Utils/vip/check_uvm_log.py

include ../../../Utils/vip/Makefile
