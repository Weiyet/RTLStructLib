from .sequences.dll_vip_read_seq import DllVipReadSeq
from .sequences.dll_vip_insert_seq import DllVipInsertSeq
from .sequences.dll_vip_delete_seq import DllVipDeleteSeq
import cocotb
from Utils.vip.pyuvm.pin_agent import run
from Utils.vip.pyuvm.linear_list import LinearList
from .agent.dll_vip_agent import DllVipAgent
from .agent.dll_vip_monitor import DllVipMonitor
from .agent.dll_vip_driver import DllVipDriver
from .env.dll_vip_env import DllVipEnv
from .env.dll_vip_scoreboard import DllVipScoreboard


class DllInterface(LinearList):
    config_key = "dll_vip_cfg"
    sequence_types = (DllVipDeleteSeq, DllVipInsertSeq, DllVipReadSeq,)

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
        item.result_pre_addr = q["pre_node_addr"]

    agent_type = DllVipAgent
    monitor_type = DllVipMonitor
    driver_type = DllVipDriver
    env_type = DllVipEnv
    scoreboard_type = DllVipScoreboard


@cocotb.test()
async def dll_simple_test(dut):
    await run(DllInterface(dut, active=True))


@cocotb.test()
async def dll_passive_test(dut):
    await run(DllInterface(dut, active=False))
