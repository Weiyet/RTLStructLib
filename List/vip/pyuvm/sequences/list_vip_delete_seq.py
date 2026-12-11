from .list_vip_base_seq import ListVipBaseSeq
from ..common.list_vip_types import ListOp


class ListVipDeleteSeq(ListVipBaseSeq):
    def __init__(self, name="delete_sequence"):
        super().__init__(name)
        self.num_deletes = 3

    async def body(self):
        for _ in range(self.num_deletes):
            await self.send(ListOp.DELETE, self.cfg.random.randint(0, self.cfg.index_mask))
