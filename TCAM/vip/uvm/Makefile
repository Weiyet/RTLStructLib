DEPTH ?= 16
KEY_WIDTH ?= 32
DATA_WIDTH ?= 64
TEST ?= tcam_vip_test
VERILATOR_FLAGS ?= --timescale 1ns/1ps
DEFINES += +define+TCAM_DEPTH=$(DEPTH) +define+TCAM_KEY_WIDTH=$(KEY_WIDTH) +define+TCAM_DATA_WIDTH=$(DATA_WIDTH)
CHECK_LOG = python3 ../../../Utils/vip/check_uvm_log.py

include ../../../Utils/vip/Makefile
