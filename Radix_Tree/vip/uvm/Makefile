DEPTH ?= 8
KEY_WIDTH ?= 32
VALUE_WIDTH ?= 16
TEST ?= radix_vip_test
VERILATOR_FLAGS ?= --timescale 1ns/1ps --output-groups 16
DEFINES += +define+RADIX_DEPTH=$(DEPTH) +define+RADIX_KEY_WIDTH=$(KEY_WIDTH) +define+RADIX_VALUE_WIDTH=$(VALUE_WIDTH)
CHECK_LOG = python3 ../../../Utils/vip/check_uvm_log.py

include ../../../Utils/vip/Makefile
