import cocotb
from cocotb.triggers import Timer, FallingEdge
from pyuvm import ConfigDB, uvm_test
from ..env.fifo_vip_env import FifoVipEnv
from ..sequences.fifo_vip_write_req_seq import FifoVipWriteReqSeq
from ..sequences.fifo_vip_read_req_seq import FifoVipReadReqSeq


class BaseTest(uvm_test):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "fifo_vip_cfg")
        self.env = FifoVipEnv("env", self)

    async def settle(self):
        await Timer(10 * max(self.cfg.wr_period, self.cfg.rd_period), units="ns")

    async def reset(self):
        d = self.cfg.dut
        d.wr_en.value = d.rd_en.value = 0
        d.rst.value = 1
        await self.settle()
        await FallingEdge(d.wr_clk)
        d.rst.value = 0
        await self.settle()
        assert int(d.fifo_empty.value) == 1 and int(d.fifo_full.value) == 0

    async def writes(self, count):
        seq = FifoVipWriteReqSeq("writes", self.cfg)
        seq.num_writes = count
        await seq.start(self.env.get_wr_sequencer())

    async def reads(self, count):
        seq = FifoVipReadReqSeq("reads")
        seq.num_reads = count
        await seq.start(self.env.get_rd_sequencer())

    async def drain(self):
        await self.settle()
        await self.reads(self.cfg.DEPTH + 4)
        await self.settle()
        assert int(self.cfg.dut.fifo_empty.value) == 1
        assert not self.env.sb.fifo_model, "Drain failed"

    async def boundary(self):
        await self.reads(3)
        await self.writes(self.cfg.DEPTH + 3)
        await self.settle()
        assert int(self.cfg.dut.fifo_full.value) == 1
        assert len(self.env.sb.fifo_model) == self.cfg.DEPTH
        await self.drain()
        assert self.env.sb.rejected_writes and self.env.sb.rejected_reads
