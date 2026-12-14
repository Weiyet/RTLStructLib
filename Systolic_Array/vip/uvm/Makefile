ARRAY_ROWS ?= 4
ARRAY_COLS ?= 4
K_DIM ?= 4
DATA_WIDTH ?= 8
WEIGHT_WIDTH ?= 8
ACC_WIDTH ?= 32
SIGNED_MATH ?= 1
INPUT_SKEW ?= 1
PARAMETERS = ARRAY_ROWS ARRAY_COLS K_DIM DATA_WIDTH WEIGHT_WIDTH ACC_WIDTH SIGNED_MATH INPUT_SKEW
TEST ?= sa_vip_test
DEFINES += $(foreach param,$(PARAMETERS),+define+SA_$(param)=$($(param)))
CHECK_LOG = python3 ../../../Utils/vip/check_uvm_log.py

include ../../../Utils/vip/Makefile
