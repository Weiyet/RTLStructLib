TOPLEVEL = list
MODULE = List.vip.pyuvm.tb_list
RTL_SOURCES ?= $(abspath ../../src/list.sv) $(abspath ../../src/adder.sv) $(abspath ../../src/sorter.sv)
DATA_WIDTH ?= 8
LENGTH ?= 8
SUM_METHOD ?= 0
TB_TIMEOUT_CYCLES ?= 1000
PARAMETERS = DATA_WIDTH LENGTH SUM_METHOD

include ../../../Utils/vip/pyuvm/Makefile
