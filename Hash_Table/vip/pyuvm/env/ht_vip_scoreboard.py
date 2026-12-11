from Utils.vip.pyuvm.pin_agent import Scoreboard


class HtVipScoreboard(Scoreboard):
    def write(self, sample):
        p, q = sample
        if p["rst"]:
            self.reset_seen = True
            self.model = {}
            self.pending = None
            self.result = self.count = 0
            assert not q["op_done"]
        elif q["op_done"]:
            assert self.pending is not None, "Unexpected hash completion"
            op, key, val = self.pending
            c = self.cfg
            bucket = key % c.buckets
            count = sum(k % c.buckets == bucket for k in self.model)
            self.result = 0
            error = False
            if op == 0:
                error = key not in self.model and count == c.chain
                if not error:
                    self.model[key] = val
            elif op == 1:
                error = key not in self.model
                self.model.pop(key, None)
            elif op == 2:
                error = key not in self.model
                self.result = self.model.get(key, 0)
            else:
                error = True
            self.count = sum(k % c.buckets == bucket for k in self.model) if op != 3 else 0
            assert q["op_error"] == error, "Hash error mismatch"
            self.pending = None
            self.checked += 1
        elif p["op_en"] and self.pending is None:
            self.pending = p["op_sel"], p["key_in"], p["value_in"]
            self.result = self.count = 0
        if not q["op_done"]:
            assert not q["op_error"]
        if self.pending is None:
            assert (q["value_out"], q["collision_count"]) == (self.result, self.count), "Hash result mismatch"
