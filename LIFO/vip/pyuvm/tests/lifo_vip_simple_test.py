from .lifo_vip_base_test import BaseTest
from ..common import LifoOp
from ..common.lifo_vip_seq_item import LifoVipSeqItem
from ..agent.lifo_vip_driver import drive_item
from ..sequences.lifo_vip_push_seq import LifoVipPushSeq
from ..sequences.lifo_vip_pop_seq import LifoVipPopSeq
from ..sequences.lifo_vip_random_seq import LifoVipRandomSeq


class SimpleTest(BaseTest):
    async def run_phase(self):
        self.raise_objection()
        await self.reset()
        for _ in range(3):
            await self.boundary()
        for bit in range(self.cfg.DATA_WIDTH):
            await self.send([(LifoOp.PUSH, 1 << bit), (LifoOp.POP, 0)])
        self.drop_objection()


class RandomTest(BaseTest):
    async def run_phase(self):
        self.raise_objection()
        await self.reset()
        await self.boundary()
        await self.burst(LifoVipRandomSeq, 500)
        await self.burst(LifoVipPopSeq, self.cfg.DEPTH + 2)
        self.drop_objection()


class ResetTest(BaseTest):
    async def run_phase(self):
        self.raise_objection()
        await self.reset()
        for count in (1, self.cfg.DEPTH):
            await self.burst(LifoVipPushSeq, count)
            await self.send([(LifoOp.BYPASS, (1 << self.cfg.DATA_WIDTH) - 1)])
            await self.reset()
            await self.boundary()
        self.drop_objection()


class PassiveTest(BaseTest):
    async def send(self, operations):
        assert self.env.agent.driver is None and self.env.agent.sequencer is None
        for op, data in operations:
            item = LifoVipSeqItem()
            item.op, item.data = op, data
            await drive_item(self.cfg, item)

    async def burst(self, sequence_type, count):
        assert sequence_type in (LifoVipPushSeq, LifoVipPopSeq)
        op = LifoOp.PUSH if sequence_type is LifoVipPushSeq else LifoOp.POP
        await self.send([(op, self.cfg.random.getrandbits(self.cfg.DATA_WIDTH)) for _ in range(count)])

    async def run_phase(self):
        self.raise_objection()
        await self.reset()
        await self.boundary()
        self.drop_objection()
