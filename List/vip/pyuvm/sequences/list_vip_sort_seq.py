from .list_vip_base_seq import ListVipBaseSeq
from ..common.list_vip_types import ListOp


class ListVipSortSeq(ListVipBaseSeq):
    def __init__(self, name="sort_sequence"):
        super().__init__(name)
        self.ascending = True

    async def body(self):
        await self.send(ListOp.SORT_ASC if self.ascending else ListOp.SORT_DES)
