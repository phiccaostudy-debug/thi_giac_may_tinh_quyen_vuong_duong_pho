"""21-Point MediaPipe Hands Static Pose Classifier & PoseHoldTimer (9 Combat Actions).

Purely static hand-pose recognition (no velocity dx/dy/dz or bounding-box thrust required):
  - Finger state analysis (fist, open palm, index-only, 2-finger V/sword)
  - Hand orientation (pointing up, pointing down, horizontal/vertical)
  - Two-hand geometric shapes (Ultraman '+' cross, Guard 'X' cross)
  - PoseHoldTimer: Hold-to-Trigger (140ms) for impulses & Hold-to-Sustain for stances
"""

from dataclasses import dataclass
from typing import Dict, Optional, Tuple
import time

import numpy as np

from config import ACTION_BY_CODE, ACTION_BY_IDX, NUM_CLASSES

# MediaPipe Hands 21-point landmark indices
WRIST = 0
THUMB_CMC, THUMB_MCP, THUMB_IP, THUMB_TIP = 1, 2, 3, 4
INDEX_MCP, INDEX_PIP, INDEX_DIP, INDEX_TIP = 5, 6, 7, 8
MIDDLE_MCP, MIDDLE_PIP, MIDDLE_DIP, MIDDLE_TIP = 9, 10, 11, 12
RING_MCP, RING_PIP, RING_DIP, RING_TIP = 13, 14, 15, 16
PINKY_MCP, PINKY_PIP, PINKY_DIP, PINKY_TIP = 17, 18, 19, 20

FINGER_SPECS = (
    (INDEX_MCP, INDEX_PIP, INDEX_TIP),
    (MIDDLE_MCP, MIDDLE_PIP, MIDDLE_TIP),
    (RING_MCP, RING_PIP, RING_TIP),
    (PINKY_MCP, PINKY_PIP, PINKY_TIP),
)


@dataclass
class HandBox:
    """Axis-aligned bounding box for a 21-point hand."""
    x_min: float
    y_min: float
    x_max: float
    y_max: float
    center_x: float
    center_y: float


@dataclass
class HoldResult:
    """Output from PoseHoldTimer combining static pose detection and hold/cooldown gating."""
    action_idx: int
    action_code: str
    vi_name: str
    confidence: float
    is_sustained: bool
    triggered_now: bool
    hold_progress: float  # 0.0 -> 1.0


def get_hand_box(hand_landmarks: np.ndarray) -> HandBox:
    """Compute normalized bounding box (x, y in [0, 1]) for a 21-point hand."""
    pts = np.asarray(hand_landmarks, dtype=np.float32)
    x_min = float(np.min(pts[:, 0]))
    y_min = float(np.min(pts[:, 1]))
    x_max = float(np.max(pts[:, 0]))
    y_max = float(np.max(pts[:, 1]))
    return HandBox(
        x_min=x_min,
        y_min=y_min,
        x_max=x_max,
        y_max=y_max,
        center_x=0.5 * (x_min + x_max),
        center_y=0.5 * (y_min + y_max),
    )


def _dist2d(a: np.ndarray, b: np.ndarray) -> float:
    return float(np.linalg.norm(a[:2] - b[:2]))


def _is_finger_extended(pts: np.ndarray, mcp: int, pip: int, tip: int) -> bool:
    """Rotation-invariant check whether a non-thumb finger is extended."""
    wrist = pts[WRIST]
    d_tip_wrist = _dist2d(pts[tip], wrist)
    d_pip_wrist = _dist2d(pts[pip], wrist)
    d_mcp_wrist = _dist2d(pts[mcp], wrist)
    return (d_tip_wrist > d_pip_wrist * 1.06) and (d_tip_wrist > d_mcp_wrist * 1.15)


def _is_thumb_extended(pts: np.ndarray) -> bool:
    """Check whether thumb is extended away from palm."""
    palm_ref = pts[PINKY_MCP]
    d_tip = _dist2d(pts[THUMB_TIP], palm_ref)
    d_ip = _dist2d(pts[THUMB_IP], palm_ref)
    d_mcp = _dist2d(pts[THUMB_MCP], palm_ref)
    return d_tip > max(d_ip, d_mcp) * 1.06


def _hand_axis(pts: np.ndarray) -> np.ndarray:
    """Unit 2D direction vector from wrist (0) to middle MCP (9)."""
    vec = pts[MIDDLE_MCP, :2] - pts[WRIST, :2]
    norm = float(np.linalg.norm(vec))
    if norm < 1e-5:
        return np.array([0.0, -1.0], dtype=np.float32)
    return (vec / norm).astype(np.float32)


def isFist(handLandmarks: np.ndarray) -> bool:
    """Return True if all 4 main fingers (8, 12, 16, 20) are curled into a fist."""
    pts = np.asarray(handLandmarks, dtype=np.float32)
    wrist = pts[WRIST]
    curled_count = 0
    for mcp, pip, tip in FINGER_SPECS:
        tip_closer_to_wrist = _dist2d(pts[tip], wrist) < _dist2d(pts[pip], wrist) * 1.08
        tip_near_mcp = _dist2d(pts[tip], pts[mcp]) < _dist2d(pts[pip], pts[mcp]) * 1.35
        if tip_closer_to_wrist or tip_near_mcp:
            curled_count += 1
    return curled_count >= 4


def isOpenPalm(handLandmarks: np.ndarray) -> bool:
    """Return True if 4 main fingers + thumb are extended (or 4 main fingers clearly open)."""
    pts = np.asarray(handLandmarks, dtype=np.float32)
    extended = sum(1 for mcp, pip, tip in FINGER_SPECS if _is_finger_extended(pts, mcp, pip, tip))
    return extended == 4 and _is_thumb_extended(pts)


def isIndexOnly(handLandmarks: np.ndarray) -> bool:
    """Return True if index finger is extended while middle, ring, pinky are curled."""
    pts = np.asarray(handLandmarks, dtype=np.float32)
    idx_ext = _is_finger_extended(pts, INDEX_MCP, INDEX_PIP, INDEX_TIP)
    mid_ext = _is_finger_extended(pts, MIDDLE_MCP, MIDDLE_PIP, MIDDLE_TIP)
    ring_ext = _is_finger_extended(pts, RING_MCP, RING_PIP, RING_TIP)
    pinky_ext = _is_finger_extended(pts, PINKY_MCP, PINKY_PIP, PINKY_TIP)
    return idx_ext and (not mid_ext) and (not ring_ext) and (not pinky_ext)


def isTwoFingerPose(handLandmarks: np.ndarray) -> bool:
    """Return True if index & middle fingers are extended while ring & pinky are curled (V / Sword)."""
    pts = np.asarray(handLandmarks, dtype=np.float32)
    idx_ext = _is_finger_extended(pts, INDEX_MCP, INDEX_PIP, INDEX_TIP)
    mid_ext = _is_finger_extended(pts, MIDDLE_MCP, MIDDLE_PIP, MIDDLE_TIP)
    ring_ext = _is_finger_extended(pts, RING_MCP, RING_PIP, RING_TIP)
    pinky_ext = _is_finger_extended(pts, PINKY_MCP, PINKY_PIP, PINKY_TIP)
    return idx_ext and mid_ext and (not ring_ext) and (not pinky_ext)


def isHandPointingUp(handLandmarks: np.ndarray) -> bool:
    """Return True if hand axis (wrist -> middle MCP) points upward (dy < -0.45)."""
    axis = _hand_axis(np.asarray(handLandmarks, dtype=np.float32))
    return float(axis[1]) < -0.45


def isHandPointingDown(handLandmarks: np.ndarray) -> bool:
    """Return True if hand axis (wrist -> middle MCP) points downward (dy > 0.35)."""
    axis = _hand_axis(np.asarray(handLandmarks, dtype=np.float32))
    return float(axis[1]) > 0.35


def detectCrossPlus(
    leftHand: Optional[np.ndarray],
    rightHand: Optional[np.ndarray],
) -> bool:
    """Detect Ultraman '+' Cross:
    Right hand open & pointing UP (↑), Left hand open & pointing RIGHT (→),
    with Left fingertips/palm intersecting near Right wrist/palm.
    """
    if leftHand is None or rightHand is None:
        return False
    l_pts = np.asarray(leftHand, dtype=np.float32)
    r_pts = np.asarray(rightHand, dtype=np.float32)

    if not (isOpenPalm(l_pts) and isOpenPalm(r_pts)):
        return False

    r_axis = _hand_axis(r_pts)
    if not (r_axis[1] < -0.60 and abs(r_axis[1]) > abs(r_axis[0]) * 1.3):
        return False

    l_axis = _hand_axis(l_pts)
    if not (l_axis[0] > 0.60 and abs(l_axis[0]) > abs(l_axis[1]) * 1.3):
        return False

    if abs(float(np.dot(l_axis, r_axis))) > 0.45:
        return False

    r_palm = 0.5 * (r_pts[WRIST, :2] + r_pts[MIDDLE_MCP, :2])
    l_tip = l_pts[MIDDLE_TIP, :2]
    l_palm = 0.5 * (l_pts[WRIST, :2] + l_pts[MIDDLE_MCP, :2])
    return min(float(np.linalg.norm(l_tip - r_palm)), float(np.linalg.norm(l_palm - r_palm))) < 0.24


def detectCrossX(
    leftHand: Optional[np.ndarray],
    rightHand: Optional[np.ndarray],
) -> bool:
    """Detect 'X' Guard Cross:
    Both wrists/palms overlap closely in front of the camera at opposing diagonal angles.
    """
    if leftHand is None or rightHand is None:
        return False
    l_pts = np.asarray(leftHand, dtype=np.float32)
    r_pts = np.asarray(rightHand, dtype=np.float32)

    l_palm = 0.5 * (l_pts[WRIST, :2] + l_pts[MIDDLE_MCP, :2])
    r_palm = 0.5 * (r_pts[WRIST, :2] + r_pts[MIDDLE_MCP, :2])
    palm_dist = float(np.linalg.norm(l_palm - r_palm))
    wrist_dist = float(np.linalg.norm(l_pts[WRIST, :2] - r_pts[WRIST, :2]))
    if min(palm_dist, wrist_dist) > 0.22:
        return False

    l_axis = _hand_axis(l_pts)
    r_axis = _hand_axis(r_pts)
    if l_axis[1] > 0.25 or r_axis[1] > 0.25:
        return False

    opposing_tilt = (l_axis[0] > 0.16 and r_axis[0] < -0.16)
    wrists_crossed = l_pts[WRIST, 0] > (r_pts[WRIST, 0] - 0.04)
    return opposing_tilt or wrists_crossed


class PoseHoldTimer:
    """Hold-to-Trigger & Hold-to-Sustain state machine with cooldown gating."""

    def __init__(self):
        self.active_pose_idx: int = 0
        self.hold_start_ts: float = 0.0
        self.last_trigger_ts: Dict[int, float] = {}
        self.sustained_active: bool = False

    def reset(self) -> None:
        self.active_pose_idx = 0
        self.hold_start_ts = 0.0
        self.last_trigger_ts.clear()
        self.sustained_active = False

    def update(self, raw_pose_idx: int, confidence: float, now: Optional[float] = None) -> HoldResult:
        ts = time.perf_counter() if now is None else now
        spec = ACTION_BY_IDX[raw_pose_idx]

        if raw_pose_idx != self.active_pose_idx:
            self.active_pose_idx = raw_pose_idx
            self.hold_start_ts = ts
            self.sustained_active = False

        elapsed = max(0.0, ts - self.hold_start_ts)
        hold_req = max(spec.hold_sec, 1e-3)
        progress = min(1.0, elapsed / hold_req)

        triggered = False
        if raw_pose_idx == 0:
            self.sustained_active = True
            progress = 1.0
        elif spec.is_sustained:
            if elapsed >= spec.hold_sec:
                self.sustained_active = True
                triggered = True
        else:
            last_t = self.last_trigger_ts.get(raw_pose_idx, -1e9)
            if elapsed >= spec.hold_sec and (ts - last_t) >= spec.cooldown_sec:
                triggered = True
                self.last_trigger_ts[raw_pose_idx] = ts
                # Reset hold start so holding PUNCH naturally chains combo after cooldown + hold_sec
                self.hold_start_ts = ts
                progress = 1.0

        return HoldResult(
            action_idx=raw_pose_idx,
            action_code=spec.code,
            vi_name=spec.vi_name,
            confidence=confidence,
            is_sustained=spec.is_sustained,
            triggered_now=triggered,
            hold_progress=progress,
        )


class HandGestureClassifier:
    """Static 21-point MediaPipe Hands pose classifier with EMA coordinate smoothing."""

    def __init__(self, smooth_alpha: float = 0.58):
        self.smooth_alpha = smooth_alpha
        self.smoothed: Dict[str, Optional[np.ndarray]] = {"Left": None, "Right": None}

    def reset(self) -> None:
        self.smoothed = {"Left": None, "Right": None}

    def _smooth_hand(self, side: str, raw: Optional[np.ndarray]) -> Optional[np.ndarray]:
        if raw is None:
            self.smoothed[side] = None
            return None
        prev = self.smoothed[side]
        if prev is None:
            sm = raw.astype(np.float32).copy()
        else:
            sm = (self.smooth_alpha * raw + (1.0 - self.smooth_alpha) * prev).astype(np.float32)
        self.smoothed[side] = sm
        return sm

    def classify(
        self,
        raw_hands: Dict[str, Optional[np.ndarray]],
    ) -> Tuple[int, float, np.ndarray, Dict[str, Optional[np.ndarray]], Dict[str, Optional[HandBox]]]:
        """Classify current static hand pose -> (best_idx, best_conf, probs[9], smoothed_hands, boxes)."""
        l_pts = self._smooth_hand("Left", raw_hands.get("Left"))
        r_pts = self._smooth_hand("Right", raw_hands.get("Right"))

        l_box = get_hand_box(l_pts) if l_pts is not None else None
        r_box = get_hand_box(r_pts) if r_pts is not None else None

        l_fist = isFist(l_pts) if l_pts is not None else False
        r_fist = isFist(r_pts) if r_pts is not None else False
        l_open = isOpenPalm(l_pts) if l_pts is not None else False
        r_open = isOpenPalm(r_pts) if r_pts is not None else False
        l_idx = isIndexOnly(l_pts) if l_pts is not None else False
        r_idx = isIndexOnly(r_pts) if r_pts is not None else False
        l_two = isTwoFingerPose(l_pts) if l_pts is not None else False

        best_idx = 0
        best_conf = 0.85

        # 6. SPECIAL_BEAM: '+' cross (Right open UP, Left open RIGHT)
        if detectCrossPlus(l_pts, r_pts):
            best_idx, best_conf = ACTION_BY_CODE["SPECIAL_BEAM"].idx, 0.96

        # 7. BLOCK: 'X' cross
        elif detectCrossX(l_pts, r_pts):
            best_idx, best_conf = ACTION_BY_CODE["BLOCK"].idx, 0.95

        # 3. JUMP: Both hands open pointing UP
        elif l_open and r_open and isHandPointingUp(l_pts) and isHandPointingUp(r_pts):
            best_idx, best_conf = ACTION_BY_CODE["JUMP"].idx, 0.94

        # 8. DUCK: Both hands open pointing DOWN (palms/fingers down)
        elif l_open and r_open and isHandPointingDown(l_pts) and isHandPointingDown(r_pts):
            best_idx, best_conf = ACTION_BY_CODE["DUCK"].idx, 0.94

        # 5. KICK: Left hand 2-finger V / Sword pose (index + middle extended)
        elif l_two:
            best_idx, best_conf = ACTION_BY_CODE["KICK"].idx, 0.93

        # 4. PUNCH:
        #   (a) Right index-only while Left is NOT a fist (e.g. open/lowered/absent)
        #   (b) Right fist held high while Left is absent or lowered far below Right
        elif (r_idx and not l_fist) or (
            r_fist and r_box is not None and (
                l_box is None or (l_box.center_y > r_box.center_y + 0.18 and r_box.center_y < 0.48)
            )
        ):
            best_idx, best_conf = ACTION_BY_CODE["PUNCH"].idx, 0.92

        # 1. MOVE_FORWARD: Right fist + Left open/index-only
        elif r_fist and (l_open or l_idx):
            best_idx, best_conf = ACTION_BY_CODE["MOVE_FORWARD"].idx, 0.92

        # 2. MOVE_BACK: Left fist + Right open/index-only
        elif l_fist and (r_open or r_idx):
            best_idx, best_conf = ACTION_BY_CODE["MOVE_BACK"].idx, 0.92

        # 0. IDLE: Both fists
        elif l_fist and r_fist:
            best_idx, best_conf = 0, 0.96

        probs = np.full(NUM_CLASSES, 0.01, dtype=np.float32)
        probs[best_idx] = best_conf
        probs /= float(np.sum(probs))

        return best_idx, best_conf, probs, {"Left": l_pts, "Right": r_pts}, {"Left": l_box, "Right": r_box}
