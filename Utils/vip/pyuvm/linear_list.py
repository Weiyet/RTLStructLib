"""Pin-level stimulus and ordered address model for linked lists."""
from .pin_agent import Interface, Scoreboard


class LinearList(Interface):
    inputs = ("rst", "op_start", "op", "addr_in", "data_in")
    outputs = ("op_done", "fault", "data_out", "next_node_addr", "length", "head", "tail", "full", "empty")
    start_pin = "op_start"

    def __init__(self, dut, active):
        super().__init__(dut, active)
        self.n = int(dut.MAX_NODE.value)
        if hasattr(dut, "pre_node_addr"):
            self.outputs += ("pre_node_addr",)

    def requests(self):
        n = self.n
        data_mask = (1 << len(self.dut.data_in)) - 1
        def cmd(op, addr, data=0):
            return dict(op_start=1, op=op, addr_in=addr, data_in=data & data_mask)
        for _ in range(2):
            yield dict(rst=1)
            for i in range(n):
                yield cmd(5, n, i % 3)
            yield cmd(1, n, 1)
            for i in range(n+1):
                yield cmd(0, i)
            yield cmd(2, 0, 0)
            yield cmd(5, 0, 1)
            for i in range(n):
                yield cmd(0, i)
            for _ in range(150):
                yield cmd(self.rng.randrange(8), self.rng.randrange(n+1),
                          self.rng.getrandbits(len(self.dut.data_in)))


class LinearScoreboard(Scoreboard):
    def read_links(self, addresses, pos):
        previous = addresses[pos-1] if pos else self.cfg.n
        following = addresses[pos+1] if pos+1 < len(addresses) else self.cfg.n
        return previous, following

    def write(self, sample):
        pre, post = sample
        n = self.cfg.n
        if pre["rst"]:
            self.reset_seen = True
            self.nodes = []
            self.held = (0, n, n)
            self.pending = None
            assert not post["op_done"] and not post["fault"]
        else:
            if pre["op_start"] and self.pending is None:
                self.pending = pre
            if post["op_done"]:
                assert self.pending is not None, "Unexpected list completion"
                req = self.pending
                op, addr, data = req["op"], req["addr_in"], req["data_in"]
                addresses = [a for a, _ in self.nodes]
                values = [v for _, v in self.nodes]
                pos = addresses.index(addr) if addr in addresses else None
                fault = False
                if op == 0:
                    fault = pos is None
                    if not fault:
                        self.held = (values[pos], *self.read_links(addresses, pos))
                elif op in (1, 5):
                    if op == 5 or addr >= n:
                        pos = min(addr, len(values))
                    fault = len(values) == n or pos is None
                    if not fault:
                        free = next(i for i in range(n) if i not in addresses)
                        self.nodes.insert(pos, (free, data))
                elif op in (2, 3, 7):
                    if op == 2:
                        pos = values.index(data) if data in values else None
                    if op == 7:
                        pos = addr if addr < len(values) else None
                    fault = pos is None
                    if not fault:
                        self.nodes.pop(pos)
                else:
                    fault = True
                assert post["fault"] == fault, "List fault mismatch"
                self.checked += 1
                self.pending = None
            else:
                assert not post["fault"]
        count = len(self.nodes)
        assert post["length"] == count and post["empty"] == (count == 0) and post["full"] == (count == n)
        assert post["head"] == (self.nodes[0][0] if count else n)
        assert post["tail"] == (self.nodes[-1][0] if count else n)
        assert post["data_out"] == self.held[0] and post["next_node_addr"] == self.held[2], "List read mismatch"
        if "pre_node_addr" in post:
            assert post["pre_node_addr"] == self.held[1], "Previous link mismatch"
