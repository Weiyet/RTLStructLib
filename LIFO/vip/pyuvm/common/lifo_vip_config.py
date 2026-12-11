"""LIFO interface configuration shared by active and passive agents."""
import random
from pyuvm import uvm_object


class LifoVipConfig(uvm_object):
    def __init__(self, name="lifo_vip_config"):
        super().__init__(name)
        self.DEPTH, self.DATA_WIDTH = 12, 8
        self.has_agent = self.enable_scoreboard = self.is_active = True
        self.dut = None
        self.timeout_cycles = 100000
        self.random = random.Random(123)

    @classmethod
    def from_dut(cls, dut, seed=123, timeout_cycles=100000):
        cfg = cls()
        cfg.dut = dut
        cfg.DEPTH = int(dut.DEPTH.value)
        cfg.DATA_WIDTH = len(dut.data_wr)
        cfg.random = random.Random(seed)
        cfg.timeout_cycles = timeout_cycles
        return cfg
