from .sequences.sll_vip_read_seq import SllVipReadSeq
from .sequences.sll_vip_insert_seq import SllVipInsertSeq
from .sequences.sll_vip_delete_seq import SllVipDeleteSeq
import cocotb
from Utils.vip.pyuvm.pin_agent import run
from Utils.vip.pyuvm.linear_list import LinearList
from .agent.sll_vip_agent import SllVipAgent
from .agent.sll_vip_monitor import SllVipMonitor
from .agent.sll_vip_driver import SllVipDriver
from .env.sll_vip_env import SllVipEnv
from .env.sll_vip_scoreboard import SllVipScoreboard


class SllInterface(LinearList):
    config_key = "sll_vip_cfg"
    sequence_types = (SllVipDeleteSeq, SllVipInsertSeq, SllVipReadSeq,)

    def __init__(self, dut, active):
        super().__init__(dut, active)
        self.DATA_WIDTH = int(dut.DATA_WIDTH.value)
        self.MAX_NODE = int(dut.MAX_NODE.value)

    def item_pins(self, item):
        return dict(op_start=int(item.op.name != "IDLE"), op=item.op.value, addr_in=item.addr, data_in=item.data)

    def update_item(self, item, q):
        item.result_data, item.result_next_addr = q["data_out"], q["next_node_addr"]
        item.op_done, item.fault = q["op_done"], q["fault"]
        item.current_len, item.current_head, item.current_tail = q["length"], q["head"], q["tail"]

    agent_type = SllVipAgent
    monitor_type = SllVipMonitor
    driver_type = SllVipDriver
    env_type = SllVipEnv
    scoreboard_type = SllVipScoreboard


@cocotb.test()
async def sll_simple_test(dut):
    await run(SllInterface(dut, active=True))


@cocotb.test()
async def sll_passive_test(dut):
    await run(SllInterface(dut, active=False))
