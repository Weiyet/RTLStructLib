from .sequences.ht_vip_search_seq import HtVipSearchSeq
from .sequences.ht_vip_insert_seq import HtVipInsertSeq
from .sequences.ht_vip_delete_seq import HtVipDeleteSeq
import cocotb
from Utils.vip.pyuvm.pin_agent import run
from Utils.vip.pyuvm.pin_agent import Interface
from .agent.ht_vip_agent import HtVipAgent
from .agent.ht_vip_monitor import HtVipMonitor
from .agent.ht_vip_driver import HtVipDriver
from .env.ht_vip_env import HtVipEnv
from .env.ht_vip_scoreboard import HtVipScoreboard


class HtInterface(Interface):
    config_key = "ht_vip_cfg"
    sequence_types = (HtVipDeleteSeq, HtVipInsertSeq, HtVipSearchSeq,)

    def __init__(self, dut, active):
        super().__init__(dut, active)
        self.KEY_WIDTH = int(dut.KEY_WIDTH.value)
        self.VALUE_WIDTH = int(dut.VALUE_WIDTH.value)
        self.CHAINING_SIZE = int(dut.CHAINING_SIZE.value)
        self.TOTAL_INDEX = int(dut.TOTAL_INDEX.value)

        self.buckets = self.TOTAL_INDEX

        self.chain = self.CHAINING_SIZE

    def item_pins(self, item):
        return dict(op_en=int(item.op.name != "IDLE"), op_sel=item.op.value, key_in=item.key, value_in=item.value)

    def update_item(self, item, q):
        item.result_value, item.collision_count = q["value_out"], q["collision_count"]
        item.op_done, item.op_error = q["op_done"], q["op_error"]

    agent_type = HtVipAgent
    monitor_type = HtVipMonitor
    driver_type = HtVipDriver
    env_type = HtVipEnv
    scoreboard_type = HtVipScoreboard
    inputs = ("rst", "op_en", "op_sel", "key_in", "value_in")
    outputs = ("op_done", "op_error", "collision_count", "value_out")
    start_pin = "op_en"

    def requests(self):
        mask = (1 << len(self.dut.key_in))-1
        def cmd(op,key):
            return dict(op_en=1, op_sel=op, key_in=key & mask,
                        value_in=self.rng.getrandbits(len(self.dut.value_in)))
        for _ in range(2):
            yield dict(rst=1)
            keys = [i*self.buckets for i in range(self.chain+1)]
            for op in (0,0,2,1,2,3):
                for key in keys:
                    yield cmd(op,key)
            for _ in range(150):
                yield cmd(self.rng.randrange(4), self.rng.choice(keys+[self.rng.getrandbits(len(self.dut.key_in))]))


@cocotb.test()
async def ht_simple_test(dut):
    await run(HtInterface(dut, active=True))


@cocotb.test()
async def ht_passive_test(dut):
    await run(HtInterface(dut, active=False))
