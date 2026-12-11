from pyuvm import ConfigDB, uvm_test
from ..env.list_vip_env import ListVipEnv
from ..common.list_vip_types import ListOp
from ..common.list_vip_seq_item import ListVipSeqItem
from ..agent.list_vip_driver import reset_dut
from ..sequences.list_vip_base_seq import ListVipBaseSeq


class BaseTest(uvm_test):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "list_vip_cfg")
        self.env = ListVipEnv("env", self)

    async def reset(self):
        await reset_dut(self.cfg)

    async def send(self, op, index=0, data=0, abort=False):
        item = ListVipSeqItem()
        item.op, item.index, item.data, item.abort = op, index, data, abort
        seq = ListVipBaseSeq()
        seq.cfg, seq.items = self.cfg, [item]
        await seq.start(self.env.get_sequencer())

    async def check_contents(self):
        # Read every physical index: the independent scoreboard decides validity/data.
        for i in range(self.cfg.LENGTH):
            await self.send(ListOp.READ, i)
        await self.send(ListOp.SUM)

    async def boundary(self):
        for op in (ListOp.READ, ListOp.DELETE, ListOp.FIND_ALL, ListOp.FIND_1ST,
                   ListOp.SUM, ListOp.SORT_ASC, ListOp.SORT_DES):
            await self.send(op)
        for i in range(self.cfg.LENGTH):
            await self.send(ListOp.INSERT, 0 if i % 2 else self.cfg.index_mask,
                            self.cfg.data_mask if i % 2 else 0)
        await self.send(ListOp.INSERT, 0, 1)
        await self.check_contents()
        for value in (0, self.cfg.data_mask):
            await self.send(ListOp.FIND_1ST, data=value)
            await self.send(ListOp.FIND_ALL, data=value)
        for op in (ListOp.SORT_ASC, ListOp.SORT_DES):
            await self.send(op)
            await self.check_contents()
        for _ in range(self.cfg.LENGTH):
            await self.send(ListOp.DELETE, 0)
            await self.check_contents()
        # Full-width carry and consecutive search matches.
        for _ in range(self.cfg.LENGTH):
            await self.send(ListOp.INSERT, self.cfg.index_mask, self.cfg.data_mask)
        await self.send(ListOp.SUM)
        await self.send(ListOp.FIND_ALL, data=self.cfg.data_mask)
        await self.send(ListOp.FIND_ALL, data=0)
        await self.send(ListOp.FIND_1ST, data=0)
        for _ in range(self.cfg.LENGTH):
            await self.send(ListOp.DELETE, 0)
