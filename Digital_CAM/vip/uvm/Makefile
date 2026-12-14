DEPTH ?= 16
KEY_WIDTH ?= 32
DATA_WIDTH ?= 64
TEST ?= cam_vip_test
DEFINES += +define+CAM_DEPTH=$(DEPTH) +define+CAM_KEY_WIDTH=$(KEY_WIDTH) +define+CAM_DATA_WIDTH=$(DATA_WIDTH)
CHECK_LOG = python3 ../../../Utils/vip/check_uvm_log.py

include ../../../Utils/vip/Makefile
