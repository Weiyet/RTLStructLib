from .list_vip_base_seq import ListVipBaseSeq
from ..common.list_vip_types import ListOp


class ListVipInsertSeq(ListVipBaseSeq):
    def __init__(self, name="insert_sequence"):
        super().__init__(name)
        self.num_inserts = 5
        self.random_index = False

    async def body(self):
        for _ in range(self.num_inserts):
            index = self.cfg.random.randint(0, self.cfg.index_mask) if self.random_index else self.cfg.index_mask
            await self.send(ListOp.INSERT, index, self.cfg.random.getrandbits(self.cfg.DATA_WIDTH))
