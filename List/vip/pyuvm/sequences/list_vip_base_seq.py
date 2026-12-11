from pyuvm import ConfigDB, uvm_sequence
from ..common.list_vip_seq_item import ListVipSeqItem


class ListVipBaseSeq(uvm_sequence):
    def __init__(self, name="list_sequence"):
        super().__init__(name)
        self.cfg = None
        self.items = []

    async def pre_body(self):
        if self.cfg is None:
            self.cfg = ConfigDB().get(None, "", "list_vip_cfg")

    async def send(self, op, index=0, data=0):
        item = ListVipSeqItem()
        item.op, item.index, item.data = op, index, data
        await self.start_item(item)
        await self.finish_item(item)

    async def body(self):
        for item in self.items:
            await self.start_item(item)
            await self.finish_item(item)
