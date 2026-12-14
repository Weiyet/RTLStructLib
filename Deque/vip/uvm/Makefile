DEPTH ?= 8
DATA_WIDTH ?= 8
TEST ?= deque_vip_test
DEFINES += +define+DEQUE_DEPTH=$(DEPTH) +define+DEQUE_WIDTH=$(DATA_WIDTH)
CHECK_LOG = python3 ../../../Utils/vip/check_uvm_log.py

include ../../../Utils/vip/Makefile
