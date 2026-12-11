"""Independent stack and held-output model, driven only by the monitor."""
from pyuvm import ConfigDB, uvm_subscriber


class LifoVipScoreboard(uvm_subscriber):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "lifo_vip_cfg")
        self.expected_queue = []
        self.output = 0
        self.push_count = self.pop_count = self.bypass_count = self.reset_seen = 0
        self.rejected_pushes = self.rejected_pops = 0
        self.bypass_depths = set()

    def write(self, sample):
        pre, post = sample
        if pre["rst"]:
            self.expected_queue.clear()
            self.output = 0
            self.reset_seen += 1
        elif pre["wr_en"] and pre["rd_en"]:
            self.output = pre["data_wr"]
            self.bypass_count += 1
            self.bypass_depths.add(len(self.expected_queue))
        elif pre["wr_en"]:
            if len(self.expected_queue) < self.cfg.DEPTH:
                self.expected_queue.append(pre["data_wr"])
                self.push_count += 1
            else:
                self.rejected_pushes += 1
        elif pre["rd_en"]:
            if self.expected_queue:
                self.output = self.expected_queue.pop()
                self.pop_count += 1
            else:
                self.rejected_pops += 1
        assert post["data_rd"] == self.output, "LIFO data mismatch"
        assert post["lifo_full"] == (len(self.expected_queue) == self.cfg.DEPTH), "LIFO full mismatch"
        assert post["lifo_empty"] == (not self.expected_queue), "LIFO empty mismatch"

    def check_phase(self):
        assert self.reset_seen and self.push_count and self.pop_count, "No verified LIFO traffic"
        assert not self.expected_queue, "Unconsumed LIFO entries"

    def report_phase(self):
        self.logger.info("LIFO VIP PASSED: %d pushes, %d pops, %d bypasses",
                         self.push_count, self.pop_count, self.bypass_count)
