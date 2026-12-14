import cocotb

from Utils.vip.pyuvm import pin_agent
from Utils.vip.pyuvm.linear_list import LinearList, LinearScoreboard


class CircularScoreboard(LinearScoreboard):
    def read_links(self, addresses, pos):
        return addresses[pos-1], addresses[(pos+1) % len(addresses)]

    def write(self, sample):
        pre, post = sample
        if pre["op_start"] and self.pending is None and not pre["rst"]:
            self.held = (0, self.cfg.n, self.cfg.n)
            assert post["busy"], "Command did not enter busy state"
        super().write(sample)
        assert post["busy"] == (self.pending is not None), "Unexpected busy state"


class CircularInterface(LinearList):
    outputs = LinearList.outputs + ("busy",)
    config_key = "cll_vip_cfg"
    env_type = pin_agent.Environment
    agent_type = pin_agent.Agent
    driver_type = pin_agent.Driver
    monitor_type = pin_agent.Monitor
    scoreboard_type = CircularScoreboard
    sequence_types = ()

    def requests(self):
        yield dict(rst=1)
        yield dict(op_start=1, op=1, addr_in=self.n, data_in=1)
        yield dict(op_start=1, op=0, addr_in=0)
        yield dict(op_start=1, op=3, addr_in=0)
        yield dict(op_start=1, op=0, addr_in=0)
        yield from super().requests()


@cocotb.test()
async def cll_vip_active_test(dut):
    await pin_agent.run(CircularInterface(dut, active=True))


@cocotb.test()
async def cll_vip_passive_test(dut):
    await pin_agent.run(CircularInterface(dut, active=False))
