from pyuvm import ConfigDB, uvm_env
from ..agent.lifo_vip_agent import LifoVipAgent
from .lifo_vip_scoreboard import LifoVipScoreboard


class LifoVipEnv(uvm_env):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "lifo_vip_cfg")
        self.agent = LifoVipAgent("agent", self) if self.cfg.has_agent else None
        self.scoreboard = LifoVipScoreboard("scoreboard", self) if self.cfg.enable_scoreboard else None

    def connect_phase(self):
        if self.agent is not None and self.scoreboard is not None:
            self.agent.monitor.ap.connect(self.scoreboard.analysis_export)

    def get_sequencer(self):
        return self.agent.sequencer if self.agent else None
