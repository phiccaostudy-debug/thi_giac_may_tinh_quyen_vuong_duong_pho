"""Anti-False-Trigger Temporal Action Post-Processor.

Combines:
  1. Exponential Moving Average (EMA) probability smoothing across sliding windows
  2. Motion energy gating (prevents impulse punches/kicks when body is still)
  3. Consecutive confirmation frames + hysteresis
  4. Per-action refractory cooldowns (stops 1 punch from firing 2-3 game events)
"""

from dataclasses import dataclass
from typing import Optional
import time
import numpy as np

from config import ACTION_BY_IDX, NUM_CLASSES


@dataclass
class TriggerEvent:
    action_idx: int
    action_code: str
    vi_name: str
    confidence: float
    is_sustained: bool
    triggered_now: bool  # True on new impulse edge or active sustained hold


class ActionPostProcessor:
    def __init__(
        self,
        conf_threshold: float = 0.72,
        ema_alpha: float = 0.60,
        confirm_frames: int = 2,
        global_cooldown_sec: float = 0.14,
    ):
        self.conf_threshold = conf_threshold
        self.ema_alpha = ema_alpha
        self.confirm_frames = confirm_frames
        self.global_cooldown_sec = global_cooldown_sec

        self.ema_probs: Optional[np.ndarray] = None
        self.candidate_idx: int = 0
        self.candidate_streak: int = 0
        self.last_trigger_time: dict[int, float] = {}
        self.last_global_trigger: float = 0.0
        self.active_sustained: int = 0

    def reset(self) -> None:
        self.ema_probs = None
        self.candidate_idx = 0
        self.candidate_streak = 0
        self.last_trigger_time.clear()
        self.last_global_trigger = 0.0
        self.active_sustained = 0

    def update(
        self,
        raw_probs: np.ndarray,
        motion_energy: float,
        now: Optional[float] = None,
    ) -> TriggerEvent:
        """Process softmax probabilities for the current sliding window."""
        ts = time.perf_counter() if now is None else now
        probs = np.asarray(raw_probs, dtype=np.float32)

        if self.ema_probs is None:
            self.ema_probs = probs.copy()
        else:
            self.ema_probs = self.ema_alpha * probs + (1.0 - self.ema_alpha) * self.ema_probs

        pred_idx = int(np.argmax(self.ema_probs))
        conf = float(self.ema_probs[pred_idx])
        spec = ACTION_BY_IDX[pred_idx]

        # Motion energy gate suppresses phantom impulse triggers when still
        if pred_idx != 0 and not spec.is_sustained:
            if motion_energy < spec.min_energy:
                pred_idx = 0
                conf = float(self.ema_probs[0])
                spec = ACTION_BY_IDX[0]

        # Confidence threshold check with hysteresis for active sustained actions
        eff_thresh = self.conf_threshold - 0.10 if (spec.is_sustained and pred_idx == self.active_sustained and pred_idx != 0) else self.conf_threshold
        if pred_idx != 0 and conf < eff_thresh:
            pred_idx = 0
            conf = float(self.ema_probs[0])
            spec = ACTION_BY_IDX[0]

        # Streak tracking
        if pred_idx == self.candidate_idx:
            self.candidate_streak += 1
        else:
            self.candidate_idx = pred_idx
            self.candidate_streak = 1

        triggered = False
        if pred_idx == 0:
            self.active_sustained = 0
        elif spec.is_sustained:
            if self.candidate_streak >= self.confirm_frames:
                self.active_sustained = pred_idx
                triggered = True
        else:
            self.active_sustained = 0
            last_act = self.last_trigger_time.get(pred_idx, -1e9)
            if (
                self.candidate_streak == self.confirm_frames
                and (ts - last_act) >= spec.cooldown_sec
                and (ts - self.last_global_trigger) >= self.global_cooldown_sec
            ):
                triggered = True
                self.last_trigger_time[pred_idx] = ts
                self.last_global_trigger = ts

        return TriggerEvent(
            action_idx=pred_idx,
            action_code=spec.code,
            vi_name=spec.vi_name,
            confidence=conf,
            is_sustained=spec.is_sustained,
            triggered_now=triggered,
        )
