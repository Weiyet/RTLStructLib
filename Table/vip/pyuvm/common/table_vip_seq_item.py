"""Table VIP Sequence Item"""
from pyuvm import uvm_sequence_item
from . import TableOp
import random

class TableVipSeqItem(uvm_sequence_item):
    def __init__(self, name="table_vip_seq_item"):
        super().__init__(name)
        # Operation type
        self.op = TableOp.WRITE

        # Write operation (supports multiple writes)
        self.wr_en = [0, 0]  # 2 write enables
        self.index_wr = [0, 0]  # 2 write indices
        self.data_wr = [0, 0]  # 2 write data

        # Read operation (supports multiple reads)
        self.rd_en = 0
        self.index_rd = [0, 0]  # 2 read indices

        # Read results
        self.data_rd = [0, 0]  # 2 read data

        # Config reference
        self.cfg = None

    def randomize(self, op=None):
        self.op = random.choice(list(TableOp)) if op is None else op
        writes = self.cfg.INPUT_RATE if self.cfg else 2
        reads = self.cfg.OUTPUT_RATE if self.cfg else 2
        size = self.cfg.TABLE_SIZE if self.cfg else 32
        width = self.cfg.DATA_WIDTH if self.cfg else 8
        self.wr_en = [random.randrange(2) if self.op == TableOp.WRITE else 0 for _ in range(writes)]
        if self.op == TableOp.WRITE and not any(self.wr_en):
            self.wr_en[0] = 1
        self.index_wr = [random.randrange(size) for _ in range(writes)]
        self.data_wr = [random.getrandbits(width) for _ in range(writes)]
        self.rd_en = int(self.op == TableOp.READ)
        self.index_rd = [random.randrange(size) for _ in range(reads)]
        return True

    def __str__(self):
        return f"{self.op.name} writes={self.wr_en} reads={self.index_rd}"
