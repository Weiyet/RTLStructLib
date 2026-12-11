from pyuvm import uvm_sequence
from ..common.lifo_vip_seq_item import LifoVipSeqItem


class LifoVipBaseSeq(uvm_sequence):
    def __init__(self, name="lifo_sequence"):
        super().__init__(name)
        self.num_trans = 10
        self.cfg = None
        self.operations = []

    async def body(self):
        assert self.cfg is not None
        for op, data in self.operations:
            item = LifoVipSeqItem()
            item.op, item.data = op, data
            await self.start_item(item)
            await self.finish_item(item)
