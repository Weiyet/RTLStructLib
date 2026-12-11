from .lifo_vip_base_seq import LifoVipBaseSeq
from ..common import LifoOp


class LifoVipPushSeq(LifoVipBaseSeq):
    async def body(self):
        assert self.cfg is not None
        self.operations = [(LifoOp.PUSH, self.cfg.random.getrandbits(self.cfg.DATA_WIDTH))
                           for _ in range(self.num_trans)]
        await super().body()
