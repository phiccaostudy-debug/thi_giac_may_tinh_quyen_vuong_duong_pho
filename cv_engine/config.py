"""Configuration for Topic 12: Quyen Vuong Duong Pho — MediaPipe Hands Static Poses (21-Point).

9 Static Hand-Pose Actions (max_num_hands = 2, no velocity/thrust required):
  0. IDLE          — Thế thủ: cả hai tay nắm đấm cố định
  1. MOVE_FORWARD  — Tiến tới: tay phải nắm đấm + tay trái xòe hoặc chỉ ngón trỏ
  2. MOVE_BACK     — Lùi lại: tay trái nắm đấm + tay phải xòe hoặc chỉ ngón trỏ
  3. JUMP          — Nhảy lên: cả hai bàn tay xòe mở hướng lên trên
  4. PUNCH         — Đấm (Combo 3 đòn): tay phải nắm đấm giơ cao (tay trái hạ/mở) hoặc chỉ ngón trỏ phải
  5. KICK          — Đá / Đá Bay: tay trái tư thế 2 ngón (V / Kiếm: trỏ + giữa duỗi thẳng)
  6. SPECIAL_BEAM  — Chiêu Điện Quang (+): giữ cố định dấu cộng (+) Ultraman
  7. BLOCK         — Phòng thủ / Phản chấn: giữ cố định hai cổ tay bắt chéo chữ X
  8. DUCK          — Né tầm cao: giữ cố định hai lòng bàn tay xòe úp/hướng xuống dưới
"""

from dataclasses import dataclass
from pathlib import Path
from typing import Dict, List, Tuple

BASE_DIR = Path(__file__).resolve().parent
DATA_DIR = BASE_DIR / "data"
CHECKPOINT_DIR = BASE_DIR / "checkpoints"
REPORT_DIR = BASE_DIR / "reports"
MODELS_CACHE_DIR = BASE_DIR / "pose_models"

TARGET_FPS = 30

# UDP bridge to Godot 4.7
UDP_HOST = "127.0.0.1"
UDP_PORT = 5055

DEFAULT_MODE = "hands"
DEFAULT_ARCH = "static_21pt"


@dataclass(frozen=True)
class ActionSpec:
    idx: int
    code: str
    vi_name: str
    hand_cue: str
    is_sustained: bool = False
    hold_sec: float = 0.14
    cooldown_sec: float = 0.28
    min_energy: float = 0.0


ACTIONS: List[ActionSpec] = [
    ActionSpec(
        0, "IDLE", "Thế thủ",
        "Giữ cố định cả hai tay nắm đấm",
        is_sustained=True, hold_sec=0.06, cooldown_sec=0.0,
    ),
    ActionSpec(
        1, "MOVE_FORWARD", "Tiến tới",
        "Tay phải nắm đấm + tay trái duỗi ngón trỏ hoặc xòe mở",
        is_sustained=True, hold_sec=0.08, cooldown_sec=0.05,
    ),
    ActionSpec(
        2, "MOVE_BACK", "Lùi lại",
        "Tay trái nắm đấm + tay phải duỗi ngón trỏ hoặc xòe mở",
        is_sustained=True, hold_sec=0.08, cooldown_sec=0.05,
    ),
    ActionSpec(
        3, "JUMP", "Nhảy lên",
        "Giữ cố định hai bàn tay xòe 5 ngón hướng lên trên",
        is_sustained=False, hold_sec=0.14, cooldown_sec=0.45,
    ),
    ActionSpec(
        4, "PUNCH", "Đấm (Combo)",
        "Giữ nắm đấm phải giơ cao (tay trái hạ/mở) hoặc chỉ ngón trỏ phải (giữ để nối combo)",
        is_sustained=False, hold_sec=0.14, cooldown_sec=0.22,
    ),
    ActionSpec(
        5, "KICK", "Đá (Phá thủ)",
        "Giữ tay trái tư thế 2 ngón (trỏ + giữa duỗi thẳng kiểu V/Kiếm)",
        is_sustained=False, hold_sec=0.14, cooldown_sec=0.26,
    ),
    ActionSpec(
        6, "SPECIAL_BEAM", "Chiêu Điện Quang (+)",
        "Giữ cố định dấu cộng (+): tay phải xòe dựng đứng, tay trái xòe nằm ngang",
        is_sustained=False, hold_sec=0.16, cooldown_sec=0.70,
    ),
    ActionSpec(
        7, "BLOCK", "Phòng thủ / Phản chấn",
        "Giữ cố định hai cổ tay bắt chéo hình chữ X trước camera",
        is_sustained=True, hold_sec=0.08, cooldown_sec=0.08,
    ),
    ActionSpec(
        8, "DUCK", "Né tầm cao",
        "Giữ cố định hai lòng bàn tay xòe, các đầu ngón hướng xuống dưới",
        is_sustained=True, hold_sec=0.08, cooldown_sec=0.08,
    ),
]

NUM_CLASSES = len(ACTIONS)
ACTION_CODES: List[str] = [a.code for a in ACTIONS]
ACTION_BY_CODE: Dict[str, ActionSpec] = {a.code: a for a in ACTIONS}
ACTION_BY_IDX: Dict[int, ActionSpec] = {a.idx: a for a in ACTIONS}

NUM_HAND_LANDMARKS = 21

HAND_CONNECTIONS: List[Tuple[int, int]] = [
    (0, 1), (0, 5), (0, 17), (5, 9), (9, 13), (13, 17),
    (1, 2), (2, 3), (3, 4),
    (5, 6), (6, 7), (7, 8),
    (9, 10), (10, 11), (11, 12),
    (13, 14), (14, 15), (15, 16),
    (17, 18), (18, 19), (19, 20),
]

HAND_LANDMARKER_URL = (
    "https://storage.googleapis.com/mediapipe-models/"
    "hand_landmarker/hand_landmarker/float16/latest/hand_landmarker.task"
)
HAND_LANDMARKER_PATH = MODELS_CACHE_DIR / "hand_landmarker.task"
