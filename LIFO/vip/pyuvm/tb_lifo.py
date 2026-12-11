"""Real-RTL tests with active or passive pyUVM components."""
import os
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import with_timeout
from cocotb.result import SimTimeoutError
from pyuvm import ConfigDB, uvm_root
from .common.lifo_vip_config import LifoVipConfig
from .tests.lifo_vip_simple_test import SimpleTest, RandomTest, ResetTest, PassiveTest


async def run(dut, test):
    cfg = LifoVipConfig.from_dut(dut, int(os.getenv("TB_SEED", "123")),
                               int(os.getenv("TB_TIMEOUT_CYCLES", "100000")))
    cfg.is_active = test is not PassiveTest
    for name in ("clk", "wr_en", "rd_en", "data_wr"):
        getattr(dut, name).value = 0
    dut.rst.value = 1
    ConfigDB().set(None, "*", "lifo_vip_cfg", cfg)
    clock = cocotb.start_soon(Clock(dut.clk, 10, units="ns").start(start_high=False))
    try:
        await with_timeout(uvm_root().run_test(test, keep_singletons=True),
                           cfg.timeout_cycles * 10, "ns")
    except SimTimeoutError as error:
        raise AssertionError("LIFO VIP watchdog expired") from error
    finally:
        clock.kill()


@cocotb.test()
async def lifo_simple_test(dut):
    await run(dut, SimpleTest)


@cocotb.test()
async def lifo_random_test(dut):
    await run(dut, RandomTest)


@cocotb.test()
async def lifo_reset_test(dut):
    await run(dut, ResetTest)


@cocotb.test()
async def lifo_passive_test(dut):
    await run(dut, PassiveTest)
