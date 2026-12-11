from cocotb.triggers import FallingEdge, Timer
from pyuvm import ConfigDB, uvm_test
from ..env.lifo_vip_env import LifoVipEnv
from ..common import LifoOp
from ..sequences.lifo_vip_base_seq import LifoVipBaseSeq
from ..sequences.lifo_vip_push_seq import LifoVipPushSeq
from ..sequences.lifo_vip_pop_seq import LifoVipPopSeq


class BaseTest(uvm_test):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "lifo_vip_cfg")
        self.env = LifoVipEnv("env", self)

    async def reset(self):
        d = self.cfg.dut
        await FallingEdge(d.clk)
        await Timer(1, units="ns")
        d.rst.value = 1
        d.wr_en.value = d.rd_en.value = 0
        await Timer(1, units="ns")
        assert int(d.data_rd.value) == 0 and int(d.lifo_empty.value) == 1
        assert int(d.lifo_full.value) == 0
        for _ in range(3):
            await FallingEdge(d.clk)
        d.rst.value = 0
        await FallingEdge(d.clk)

    async def send(self, operations):
        seq = LifoVipBaseSeq()
        seq.cfg, seq.operations = self.cfg, operations
        await seq.start(self.env.get_sequencer())

    async def burst(self, sequence_type, count):
        seq = sequence_type()
        seq.cfg, seq.num_trans = self.cfg, count
        await seq.start(self.env.get_sequencer())

    async def boundary(self):
        await self.send([(LifoOp.POP, 0), (LifoOp.IDLE, 0)])
        for depth in range(self.cfg.DEPTH + 1):
            await self.send([(LifoOp.BYPASS, self.cfg.random.getrandbits(self.cfg.DATA_WIDTH)),
                             (LifoOp.IDLE, 0)])
            if depth < self.cfg.DEPTH:
                await self.burst(LifoVipPushSeq, 1)
        await self.burst(LifoVipPushSeq, 2)
        await self.burst(LifoVipPopSeq, self.cfg.DEPTH + 2)
        sb = self.env.scoreboard
        assert sb.bypass_depths == set(range(self.cfg.DEPTH + 1))
        assert sb.rejected_pushes and sb.rejected_pops
        assert not sb.expected_queue
