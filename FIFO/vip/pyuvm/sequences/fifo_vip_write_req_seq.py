from .fifo_vip_base_seq import FifoVipBaseSeq
from ..common.fifo_vip_seq_item import FifoVipSeqItem
from ..common.fifo_vip_types import FifoOp


class FifoVipWriteReqSeq(FifoVipBaseSeq):
    def __init__(self, name="write_sequence", cfg=None):
        super().__init__(name)
        self.cfg = cfg
        self.num_writes = 1

    async def body(self):
        assert self.cfg is not None
        for i in range(self.num_writes):
            item = FifoVipSeqItem(f"write_{i}")
            await self.start_item(item)
            item.op = FifoOp.WRITE
            item.data = self.cfg.random.getrandbits(self.cfg.DATA_WIDTH)
            await self.finish_item(item)
