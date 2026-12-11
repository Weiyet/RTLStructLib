"""FIFO pin interface, clock, and test configuration."""
import random
from pyuvm import uvm_object
from .fifo_vip_types import FifoAgentMode


class FifoVipConfig(uvm_object):
    def __init__(self, name="fifo_vip_config"):
        super().__init__(name)
        self.DEPTH, self.DATA_WIDTH, self.ASYNC, self.RD_BUFFER = 16, 8, 1, 1
        self.has_wr_agent = self.has_rd_agent = self.enable_scoreboard = True
        self.wr_agent_mode = self.rd_agent_mode = FifoAgentMode.MASTER
        self.dut = None
        self.wr_period, self.rd_period = 10, 14
        self.timeout_cycles = 100000
        self.random = random.Random(123)

    @classmethod
    def from_dut(cls, dut, seed=123, timeout_cycles=100000):
        cfg = cls()
        cfg.dut = dut
        for field in ("DEPTH", "DATA_WIDTH", "ASYNC", "RD_BUFFER"):
            setattr(cfg, field, int(getattr(dut, field).value))
        cfg.random = random.Random(seed)
        cfg.timeout_cycles = timeout_cycles
        return cfg
