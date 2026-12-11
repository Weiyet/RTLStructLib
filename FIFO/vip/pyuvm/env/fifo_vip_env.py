from pyuvm import ConfigDB, uvm_env
from ..agent.fifo_vip_agent import FifoVipAgent
from .fifo_vip_scoreboard import FifoVipScoreboard


class FifoVipEnv(uvm_env):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "fifo_vip_cfg")
        self.wr_agent = FifoVipAgent("wr_agent", self, "WR") if self.cfg.has_wr_agent else None
        self.rd_agent = FifoVipAgent("rd_agent", self, "RD") if self.cfg.has_rd_agent else None
        self.sb = FifoVipScoreboard("sb", self) if self.cfg.enable_scoreboard else None

    def connect_phase(self):
        if self.sb is not None:
            if self.wr_agent is not None:
                self.wr_agent.ap.connect(self.sb.wr_sink.analysis_export)
            if self.rd_agent is not None:
                self.rd_agent.ap.connect(self.sb.rd_sink.analysis_export)

    def get_wr_sequencer(self):
        return self.wr_agent.sequencer if self.wr_agent else None

    def get_rd_sequencer(self):
        return self.rd_agent.sequencer if self.rd_agent else None
