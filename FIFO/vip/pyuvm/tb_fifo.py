"""Real-RTL pyUVM entry points; all checking is driven by pin monitors."""
import os
import cocotb
from cocotb.clock import Clock
from cocotb.result import SimTimeoutError
from cocotb.triggers import Timer, with_timeout
from pyuvm import ConfigDB, uvm_root
from .common.fifo_vip_config import FifoVipConfig
from .common.fifo_vip_types import FifoAgentMode
from .tests.fifo_vip_simple_test import SimpleTest, RandomTest, ResetTest, PassiveTest


async def common_clock(dut, period):
    level = 0
    while True:
        dut.wr_clk.value = level
        dut.rd_clk.value = level
        await Timer(period / 2, units="ns")
        level ^= 1


async def run(dut, test):
    cfg = FifoVipConfig.from_dut(dut, int(os.getenv("TB_SEED", "123")),
                               int(os.getenv("TB_TIMEOUT_CYCLES", "100000")))
    cfg.wr_period = int(os.getenv("WR_PERIOD", "10"))
    cfg.rd_period = int(os.getenv("RD_PERIOD", "14")) if cfg.ASYNC else cfg.wr_period
    assert cfg.wr_period >= 4 and cfg.rd_period >= 4
    if test is PassiveTest:
        cfg.wr_agent_mode = cfg.rd_agent_mode = FifoAgentMode.MONITOR_ONLY
    for name in ("wr_clk", "rd_clk", "wr_en", "rd_en", "data_wr"):
        getattr(dut, name).value = 0
    dut.rst.value = 1
    ConfigDB().set(None, "*", "fifo_vip_cfg", cfg)
    if cfg.ASYNC:
        clocks = [cocotb.start_soon(Clock(dut.wr_clk, cfg.wr_period, units="ns").start(start_high=False)),
                  cocotb.start_soon(Clock(dut.rd_clk, cfg.rd_period, units="ns").start(start_high=False))]
    else:
        clocks = [cocotb.start_soon(common_clock(dut, cfg.wr_period))]
    try:
        await with_timeout(uvm_root().run_test(test, keep_singletons=True),
                           cfg.timeout_cycles * max(cfg.wr_period, cfg.rd_period), "ns")
    except SimTimeoutError as error:
        raise AssertionError("FIFO VIP watchdog expired") from error
    finally:
        for clock in clocks:
            clock.kill()


@cocotb.test()
async def fifo_simple_test(dut):
    await run(dut, SimpleTest)


@cocotb.test()
async def fifo_random_test(dut):
    await run(dut, RandomTest)


@cocotb.test()
async def fifo_reset_test(dut):
    await run(dut, ResetTest)


@cocotb.test()
async def fifo_passive_test(dut):
    await run(dut, PassiveTest)
