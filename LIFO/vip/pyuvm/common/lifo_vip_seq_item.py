from pyuvm import uvm_sequence_item
from . import LifoOp


class LifoVipSeqItem(uvm_sequence_item):
    def __init__(self, name="lifo_vip_seq_item"):
        super().__init__(name)
        self.op, self.data = LifoOp.PUSH, 0
        self.read_data = 0
        self.full = self.empty = self.success = False
        self.cfg = None

    def randomize(self):
        assert self.cfg is not None, "Set cfg before randomization"
        self.op = self.cfg.random.choice(list(LifoOp))
        self.data = self.cfg.random.getrandbits(self.cfg.DATA_WIDTH)
        return True
