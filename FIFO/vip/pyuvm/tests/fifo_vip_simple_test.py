import cocotb
from .fifo_vip_base_test import BaseTest
from ..agent.fifo_vip_driver import drive_item
from ..common.fifo_vip_seq_item import FifoVipSeqItem
from ..common.fifo_vip_types import FifoOp


class SimpleTest(BaseTest):
    async def run_phase(self):
        self.raise_objection()
        await self.reset()
        for _ in range(3):
            await self.boundary()
        self.drop_objection()


class RandomTest(BaseTest):
    async def run_phase(self):
        self.raise_objection()
        await self.reset()
        await self.boundary()
        for _ in range(12):
            writer = cocotb.start_soon(self.writes(self.cfg.random.randint(1, 2*self.cfg.DEPTH+8)))
            reader = cocotb.start_soon(self.reads(self.cfg.random.randint(1, 2*self.cfg.DEPTH+8)))
            await writer
            await reader
        await self.drain()
        self.drop_objection()


class ResetTest(BaseTest):
    async def run_phase(self):
        self.raise_objection()
        await self.reset()
        for _ in range(3):
            await self.writes(self.cfg.DEPTH)
            await self.reset()
            await self.boundary()
        self.drop_objection()


class PassiveTest(BaseTest):
    async def writes(self, count):
        assert self.env.wr_agent.driver is None
        for _ in range(count):
            item = FifoVipSeqItem()
            item.op = FifoOp.WRITE
            item.data = self.cfg.random.getrandbits(self.cfg.DATA_WIDTH)
            await drive_item(self.cfg, "WR", item)

    async def reads(self, count):
        assert self.env.rd_agent.driver is None
        for _ in range(count):
            item = FifoVipSeqItem()
            item.op = FifoOp.READ
            await drive_item(self.cfg, "RD", item)

    async def run_phase(self):
        self.raise_objection()
        await self.reset()
        await self.boundary()
        self.drop_objection()
