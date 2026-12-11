import random
from pyuvm import uvm_object


class ListVipConfig(uvm_object):
    def __init__(self, name="list_vip_config"):
        super().__init__(name)
        self.LENGTH, self.DATA_WIDTH, self.SUM_METHOD = 8, 8, 0
        self.has_agent = self.enable_scoreboard = self.is_active = True
        self.dut = None
        self.timeout_cycles = 1000
        self.random = random.Random(123)

    @classmethod
    def from_dut(cls, dut, seed=123, timeout_cycles=1000):
        cfg = cls()
        cfg.dut = dut
        for name in ("LENGTH", "DATA_WIDTH", "SUM_METHOD"):
            setattr(cfg, name, int(getattr(dut, name).value))
        cfg.data_mask = (1 << cfg.DATA_WIDTH) - 1
        cfg.index_mask = (1 << len(dut.index_in)) - 1
        cfg.random = random.Random(seed)
        cfg.timeout_cycles = timeout_cycles
        return cfg
