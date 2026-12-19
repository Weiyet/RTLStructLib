DEPTH ?= 8
KEY_WIDTH ?= 16
VALUE_WIDTH ?= 32
TEST ?= bst_vip_test
TOP = avl_tb_top
VERILATOR_FLAGS ?= --timescale 1ns/1ps --output-groups 16
DEFINES += +define+BST_DEPTH=$(DEPTH) +define+BST_KEY_WIDTH=$(KEY_WIDTH) +define+BST_VALUE_WIDTH=$(VALUE_WIDTH)
CHECK_LOG = python3 ../../../Utils/vip/check_uvm_log.py

include ../../../Utils/vip/Makefile
