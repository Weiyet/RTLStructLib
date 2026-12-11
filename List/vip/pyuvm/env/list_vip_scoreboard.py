"""Independent ordered-value model with pin-based command/completion tracking."""
from collections import Counter
from pyuvm import ConfigDB, uvm_subscriber


class ListVipScoreboard(uvm_subscriber):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "list_vip_cfg")
        self.values = []
        self.pending = None
        self.accepted = self.completed = self.aborted = self.reset_seen = 0
        self.coverage = Counter()

    def write(self, sample):
        pre, post = sample
        if pre["rst"]:
            self.aborted += int(self.pending is not None)
            self.pending = None
            self.values.clear()
            self.reset_seen += 1
            assert all(value == 0 for value in post.values()), "List reset mismatch"
            return
        if pre["op_en"] and not pre["op_done"] and not pre["op_in_progress"]:
            assert self.pending is None, "Overlapping List commands"
            op, index, value = pre["op_sel"], pre["index_in"], pre["data_in"]
            matches = [i for i, stored in enumerate(self.values) if stored == value]
            error = ((op in (0, 7) and index >= len(self.values)) or
                     (op == 1 and len(self.values) == self.cfg.LENGTH) or
                     (op in (2, 3) and not matches))
            self.pending = dict(op=op, index=index, value=value, matches=matches,
                                error=int(error), seen=[], age=0)
            self.accepted += 1
        p = self.pending
        if p is None:
            assert not post["op_done"] and not post["op_in_progress"] and not post["op_error"], "Unsolicited List response"
        else:
            p["age"] += 1
            assert p["age"] <= self.cfg.timeout_cycles, "List VIP operation timed out"
            if post["op_done"] and post["op_in_progress"]:
                assert p["op"] == 2 and not post["op_error"], "Invalid intermediate completion"
                p["seen"].append(post["data_out"])
                assert p["seen"] == p["matches"][:len(p["seen"])], "List search stream mismatch"
            elif post["op_done"]:
                assert post["op_error"] == p["error"], "List error mismatch"
                op, index = p["op"], p["index"]
                if op == 2:
                    assert p["seen"] == p["matches"], "List search stream mismatch"
                if not p["error"]:
                    if op == 0:
                        assert post["data_out"] == self.values[index], "List read mismatch"
                    elif op == 1:
                        self.values.insert(min(index, len(self.values)), p["value"])
                    elif op == 3:
                        assert post["data_out"] == p["matches"][0], "List first-match mismatch"
                    elif op == 4:
                        assert post["data_out"] == sum(self.values), "List sum mismatch"
                    elif op in (5, 6):
                        self.values.sort(reverse=op == 6)
                    elif op == 7:
                        del self.values[index]
                self.completed += 1
                self.coverage[op] += 1
                self.pending = None
            else:
                assert not post["op_error"], "Error without completion"
                assert post["op_in_progress"], "Command disappeared before completion"
        assert post["len"] == len(self.values), "List length mismatch"

    def check_phase(self):
        assert self.reset_seen and self.completed > 0, "No verified List traffic"
        assert self.pending is None, "Unfinished List command"
        assert self.accepted == self.completed + self.aborted

    def report_phase(self):
        self.logger.info("LIST VIP PASSED: %d completed, %d aborted; operations=%s",
                         self.completed, self.aborted, dict(self.coverage))
