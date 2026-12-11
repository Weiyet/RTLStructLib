from .sequences.deff_vip_random_seq import DeffVipRandomSeq
import cocotb
from Utils.vip.pyuvm.pin_agent import run
from Utils.vip.pyuvm.pin_agent import Interface
from .agent.deff_vip_agent import DeffVipAgent
from .agent.deff_vip_monitor import DeffVipMonitor
from .agent.deff_vip_driver import DeffVipDriver
from .env.deff_vip_env import DeffVipEnv
from .env.deff_vip_scoreboard import DeffVipScoreboard


class DeffInterface(Interface):
    config_key = "deff_vip_cfg"
    sequence_types = (DeffVipRandomSeq,)

    def __init__(self, dut, active):
        super().__init__(dut, active)
        self.DATA_WIDTH = int(dut.DATA_WIDTH.value)
        self.RESET_VALUE = int(dut.RESET_VALUE.value)

        self.mask = (1 << self.DATA_WIDTH)-1

    def item_pins(self, item):
        return {k: getattr(item, k) for k in self.inputs if k != "rst_n"}

    def update_item(self, item, q):
        item.data_out = q["data_out"]

    agent_type = DeffVipAgent
    monitor_type = DeffVipMonitor
    driver_type = DeffVipDriver
    env_type = DeffVipEnv
    scoreboard_type = DeffVipScoreboard
    inputs = ("rst_n", "data_in", "pos_edge_latch_en", "neg_edge_latch_en")
    outputs = ("data_out",)
    both_edges = True
    reset_pin, reset_level = "rst_n", 0

    def requests(self):
        for _ in range(2):
            yield dict(rst_n=0)
            for pos, neg in [(self.mask,0),(0,self.mask),(0,0),(self.mask,self.mask)]:
                yield dict(data_in=self.mask, pos_edge_latch_en=pos, neg_edge_latch_en=neg)
                yield dict(data_in=0, pos_edge_latch_en=pos, neg_edge_latch_en=neg)
            for _ in range(150):
                yield {k:self.rng.getrandbits(len(self.dut.data_in)) for k in self.inputs if k != "rst_n"}


@cocotb.test()
async def deff_simple_test(dut):
    await run(DeffInterface(dut, active=True))


@cocotb.test()
async def deff_passive_test(dut):
    await run(DeffInterface(dut, active=False))
