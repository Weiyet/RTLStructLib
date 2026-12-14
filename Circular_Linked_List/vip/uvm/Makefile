MAX_NODE ?= 8
DATA_WIDTH ?= 8
TB_TIMEOUT_CYCLES ?= 100000
TEST ?= cll_vip_test
DEFINES += +define+CLL_MAX_NODE=$(MAX_NODE) +define+CLL_DATA_WIDTH=$(DATA_WIDTH)
PLUSARGS += +TB_TIMEOUT_CYCLES=$(TB_TIMEOUT_CYCLES)
CHECK_LOG = python3 ../../../Utils/vip/check_uvm_log.py

include ../../../Utils/vip/Makefile
