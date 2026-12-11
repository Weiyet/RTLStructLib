"""Independent queue model fed only by the two pin monitors."""
from collections import deque
from pyuvm import ConfigDB, uvm_scoreboard, uvm_subscriber


class FifoPortSubscriber(uvm_subscriber):
    def __init__(self, name, parent, side):
        super().__init__(name, parent)
        self.scoreboard, self.side = parent, side

    def write(self, item):
        self.scoreboard.observe(self.side, item)


class FifoVipScoreboard(uvm_scoreboard):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "fifo_vip_cfg")
        self.wr_sink = FifoPortSubscriber("wr_sink", self, "WR")
        self.rd_sink = FifoPortSubscriber("rd_sink", self, "RD")
        self.fifo_model = deque()
        self.output = 0
        self.wr_count = self.rd_count = self.reset_seen = 0
        self.rejected_writes = self.rejected_reads = 0

    def observe(self, side, item):
        if item["reset"]:
            self.fifo_model.clear()
            self.output = 0
            self.reset_seen += 1
            assert item["full"] and item["empty"], "Reset must block both ports"
            if side == "RD":
                assert item["data"] == 0, "Reset output mismatch"
            return
        accepted = item["enabled"] and not item["blocked"]
        if side == "WR":
            if accepted:
                assert len(self.fifo_model) < self.cfg.DEPTH, "Overflow accepted"
                self.fifo_model.append(item["data"])
                self.wr_count += 1
            elif item["enabled"]:
                self.rejected_writes += 1
        else:
            if accepted:
                assert self.fifo_model, "Underflow accepted"
                self.output = self.fifo_model.popleft()
                self.rd_count += 1
            elif item["enabled"]:
                self.rejected_reads += 1
            expected = self.output if self.cfg.RD_BUFFER or accepted else 0
            assert item["data"] == expected, "FIFO data mismatch"

    def check_phase(self):
        assert self.reset_seen and self.wr_count > 0 and self.rd_count > 0, "No verified FIFO traffic"
        assert not self.fifo_model, "Unconsumed FIFO data at end of test"

    def report_phase(self):
        self.logger.info("FIFO VIP PASSED: %d writes, %d reads, %d/%d rejected attempts",
                         self.wr_count, self.rd_count, self.rejected_writes, self.rejected_reads)
