from .fifo_vip_base_seq import FifoVipBaseSeq
from ..common.fifo_vip_seq_item import FifoVipSeqItem
from ..common.fifo_vip_types import FifoOp


class FifoVipReadReqSeq(FifoVipBaseSeq):
    def __init__(self, name="read_sequence"):
        super().__init__(name)
        self.num_reads = 1

    async def body(self):
        for i in range(self.num_reads):
            item = FifoVipSeqItem(f"read_{i}")
            await self.start_item(item)
            item.op = FifoOp.READ
            await self.finish_item(item)
