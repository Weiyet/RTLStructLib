from Utils.vip.pyuvm.pin_agent import Scoreboard


class TableVipScoreboard(Scoreboard):
    def write(self, sample):
        p, q = sample
        c = self.cfg
        if p["rst"]:
            self.reset_seen = True
            self.mem = [0] * c.size
            self.result = 0
        else:
            for i in range(c.writes):
                a = (p["index_wr"] >> (i*c.aw)) & c.amask
                if p["wr_en"] & (1 << i) and a < c.size:
                    self.mem[a] = (p["data_wr"] >> (i*c.width)) & c.mask
            if p["rd_en"]:
                self.result = 0
                for i in range(c.reads):
                    a = (p["index_rd"] >> (i*c.aw)) & c.amask
                    if a < c.size:
                        self.result |= self.mem[a] << (i*c.width)
                self.checked += 1
        assert q["data_rd"] == self.result, "Table output mismatch"
