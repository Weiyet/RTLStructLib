from .list_vip_base_seq import ListVipBaseSeq
from ..common.list_vip_types import ListOp


class ListVipSumSeq(ListVipBaseSeq):
    def __init__(self, name="sum_sequence"):
        super().__init__(name)
        pass

    async def body(self):
        await self.send(ListOp.SUM)
