from pyuvm import ConfigDB, uvm_env
from ..agent.list_vip_agent import ListVipAgent
from .list_vip_scoreboard import ListVipScoreboard


class ListVipEnv(uvm_env):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "list_vip_cfg")
        self.agent = ListVipAgent("agent", self) if self.cfg.has_agent else None
        self.scoreboard = ListVipScoreboard("scoreboard", self) if self.cfg.enable_scoreboard else None

    def connect_phase(self):
        if self.agent is not None and self.scoreboard is not None:
            self.agent.monitor.ap.connect(self.scoreboard.analysis_export)

    def get_sequencer(self):
        return self.agent.sequencer if self.agent else None
