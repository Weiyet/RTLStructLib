from .list_vip_base_seq import ListVipBaseSeq
from ..common.list_vip_types import ListOp


class ListVipFindSeq(ListVipBaseSeq):
    def __init__(self, name="find_sequence"):
        super().__init__(name)
        self.num_finds = 3
        self.find_all = False

    async def body(self):
        for _ in range(self.num_finds):
            await self.send(ListOp.FIND_ALL if self.find_all else ListOp.FIND_1ST,
                            data=self.cfg.random.getrandbits(self.cfg.DATA_WIDTH))
