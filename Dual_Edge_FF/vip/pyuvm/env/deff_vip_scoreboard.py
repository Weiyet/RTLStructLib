from Utils.vip.pyuvm.pin_agent import Scoreboard


class DeffVipScoreboard(Scoreboard):
    def write(self, sample):
        p, q = sample
        if not p["rst_n"]:
            self.reset_seen = True
            self.value = int(self.cfg.dut.RESET_VALUE.value) & self.cfg.mask
        else:
            enable = p["pos_edge_latch_en" if p["clk"] else "neg_edge_latch_en"]
            self.value = (self.value & ~enable) | (p["data_in"] & enable)
            self.checked += int(bool(enable))
        assert q["data_out"] == self.value, "Dual-edge output mismatch"
