from .list_vip_base_seq import ListVipBaseSeq
from ..common.list_vip_types import ListOp


class ListVipReadSeq(ListVipBaseSeq):
    def __init__(self, name="read_sequence"):
        super().__init__(name)
        self.num_reads = 5

    async def body(self):
        for i in range(self.num_reads):
            await self.send(ListOp.READ, i & self.cfg.index_mask)
