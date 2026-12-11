from .list_vip_base_test import BaseTest
from ..common.list_vip_types import ListOp
from ..common.list_vip_seq_item import ListVipSeqItem
from ..agent.list_vip_driver import drive_item
from ..sequences.list_vip_insert_seq import ListVipInsertSeq
from ..sequences.list_vip_delete_seq import ListVipDeleteSeq
from ..sequences.list_vip_read_seq import ListVipReadSeq
from ..sequences.list_vip_find_seq import ListVipFindSeq
from ..sequences.list_vip_sort_seq import ListVipSortSeq
from ..sequences.list_vip_sum_seq import ListVipSumSeq


class SimpleTest(BaseTest):
    async def run_phase(self):
        self.raise_objection()
        await self.reset()
        await self.boundary()
        for cls in (ListVipInsertSeq, ListVipFindSeq, ListVipSortSeq,
                    ListVipSumSeq, ListVipReadSeq, ListVipDeleteSeq):
            seq = cls()
            seq.cfg = self.cfg
            await seq.start(self.env.get_sequencer())
        await self.check_contents()
        assert len(self.env.scoreboard.coverage) == 8
        self.drop_objection()


class RandomTest(BaseTest):
    async def run_phase(self):
        self.raise_objection()
        await self.reset()
        await self.boundary()
        for _ in range(250):
            op = self.cfg.random.choice(list(ListOp))
            await self.send(op, self.cfg.random.randint(0, self.cfg.index_mask),
                            self.cfg.random.getrandbits(self.cfg.DATA_WIDTH))
            if op in (ListOp.INSERT, ListOp.DELETE, ListOp.SORT_ASC, ListOp.SORT_DES):
                await self.check_contents()
        self.drop_objection()


class ResetTest(BaseTest):
    async def run_phase(self):
        self.raise_objection()
        await self.reset()
        for count in (1, self.cfg.LENGTH):
            for _ in range(count):
                await self.send(ListOp.INSERT, self.cfg.index_mask, self.cfg.data_mask)
            await self.send(ListOp.FIND_ALL, data=self.cfg.data_mask, abort=True)
            await self.check_contents()
            await self.boundary()
        assert self.env.scoreboard.aborted == 2
        self.drop_objection()


class PassiveTest(BaseTest):
    async def send(self, op, index=0, data=0, abort=False):
        assert self.env.agent.driver is None and self.env.agent.sequencer is None
        item = ListVipSeqItem()
        item.op, item.index, item.data, item.abort = op, index, data, abort
        await drive_item(self.cfg, item)

    async def run_phase(self):
        self.raise_objection()
        await self.reset()
        await self.boundary()
        self.drop_objection()
