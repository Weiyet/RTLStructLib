from .lifo_vip_base_seq import LifoVipBaseSeq
from ..common import LifoOp


class LifoVipRandomSeq(LifoVipBaseSeq):
    async def body(self):
        assert self.cfg is not None
        self.operations = [(self.cfg.random.choice(list(LifoOp)),
                            self.cfg.random.getrandbits(self.cfg.DATA_WIDTH))
                           for _ in range(self.num_trans)]
        await super().body()
