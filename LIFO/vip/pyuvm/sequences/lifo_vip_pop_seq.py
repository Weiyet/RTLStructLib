from .lifo_vip_base_seq import LifoVipBaseSeq
from ..common import LifoOp


class LifoVipPopSeq(LifoVipBaseSeq):
    async def body(self):
        self.operations = [(LifoOp.POP, 0)] * self.num_trans
        await super().body()
