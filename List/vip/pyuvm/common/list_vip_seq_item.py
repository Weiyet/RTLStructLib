from pyuvm import uvm_sequence_item
from .list_vip_types import ListOp


class ListVipSeqItem(uvm_sequence_item):
    def __init__(self, name="list_vip_seq_item"):
        super().__init__(name)
        self.op, self.data, self.index = ListOp.READ, 0, 0
        self.cfg = None
        self.disturb = True
        self.abort = False
        self.matches = []
        self.result_data = self.current_len = 0
        self.op_done = self.op_in_progress = self.op_error = False

    def randomize_with_op(self, op):
        assert self.cfg is not None
        self.op = op
        self.data = self.cfg.random.getrandbits(self.cfg.DATA_WIDTH)
        self.index = self.cfg.random.randint(0, self.cfg.index_mask)

    def randomize(self):
        assert self.cfg is not None
        self.randomize_with_op(self.cfg.random.choice(list(ListOp)))
        return True
