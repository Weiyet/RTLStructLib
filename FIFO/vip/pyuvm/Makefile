TOPLEVEL = fifo
MODULE = FIFO.vip.pyuvm.tb_fifo
RTL_SOURCES ?= $(abspath ../../src/fifo.sv)
DEPTH ?= 16
DATA_WIDTH ?= 8
ASYNC ?= 1
RD_BUFFER ?= 1
TB_TIMEOUT_CYCLES ?= 100000
PARAMETERS = DEPTH DATA_WIDTH ASYNC RD_BUFFER

include ../../../Utils/vip/pyuvm/Makefile
