from .sequences.table_vip_write_seq import TableVipWriteSeq
from .sequences.table_vip_read_seq import TableVipReadSeq
from .sequences.table_vip_random_seq import TableVipRandomSeq
import cocotb
from Utils.vip.pyuvm.pin_agent import run
from Utils.vip.pyuvm.pin_agent import Interface
from .agent.table_vip_agent import TableVipAgent
from .agent.table_vip_monitor import TableVipMonitor
from .agent.table_vip_driver import TableVipDriver
from .env.table_vip_env import TableVipEnv
from .env.table_vip_scoreboard import TableVipScoreboard


class TableInterface(Interface):
    config_key = "table_vip_cfg"
    sequence_types = (TableVipRandomSeq, TableVipReadSeq, TableVipWriteSeq,)

    def __init__(self, dut, active):
        super().__init__(dut, active)
        self.INPUT_RATE = int(dut.INPUT_RATE.value)
        self.OUTPUT_RATE = int(dut.OUTPUT_RATE.value)
        self.DATA_WIDTH = int(dut.DATA_WIDTH.value)
        self.TABLE_SIZE = int(dut.TABLE_SIZE.value)

        self.size, self.width, self.writes, self.reads = [int(getattr(dut,k).value) for k in
            ("TABLE_SIZE", "DATA_WIDTH", "INPUT_RATE", "OUTPUT_RATE")]
        self.aw = max(1, (self.size-1).bit_length())
        self.amask, self.mask = (1 << self.aw)-1, (1 << self.width)-1

    def item_pins(self, item):
        def pack(lanes, width, count):
            return sum(int(v) << (i * width) for i, v in enumerate(lanes[:count]))
        return dict(wr_en=pack(item.wr_en, 1, self.writes), rd_en=item.rd_en,
                    index_wr=pack(item.index_wr, self.aw, self.writes),
                    data_wr=pack(item.data_wr, self.width, self.writes),
                    index_rd=pack(item.index_rd, self.aw, self.reads))

    def update_item(self, item, q):
        item.data_rd = [(q["data_rd"] >> (i*self.width)) & self.mask for i in range(self.reads)]

    agent_type = TableVipAgent
    monitor_type = TableVipMonitor
    driver_type = TableVipDriver
    env_type = TableVipEnv
    scoreboard_type = TableVipScoreboard
    inputs = ("rst", "wr_en", "rd_en", "index_wr", "index_rd", "data_wr")
    outputs = ("data_rd",)

    def requests(self):
        d = self.dut
        for _ in range(2):
            yield dict(rst=1)
            for a in range(self.size):
                yield dict(wr_en=(1 << self.writes)-1, rd_en=1,
                           index_wr=sum(a << (i*self.aw) for i in range(self.writes)),
                           index_rd=sum(a << (i*self.aw) for i in range(self.reads)),
                           data_wr=self.rng.getrandbits(len(d.data_wr)))
            for _ in range(150):
                yield {k:self.rng.getrandbits(len(getattr(d,k))) for k in self.inputs if k != "rst"}


@cocotb.test()
async def table_simple_test(dut):
    await run(TableInterface(dut, active=True))


@cocotb.test()
async def table_passive_test(dut):
    await run(TableInterface(dut, active=False))
