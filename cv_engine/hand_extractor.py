"""MediaPipe Hands wrapper supporting MediaPipe 1.x Tasks API and legacy solutions.hands.

Extracts up to 2 hands (21 3D landmarks each) and separates them into
'Left' and 'Right' slots using MediaPipe's handedness classification.
"""

from dataclasses import dataclass
from pathlib import Path
from typing import Dict, Optional
import os
import tempfile
import urllib.request

import cv2
import numpy as np

from config import HAND_LANDMARKER_PATH, HAND_LANDMARKER_URL, MODELS_CACHE_DIR


@dataclass
class HandObservation:
    """21 landmarks (x, y, z) for a single detected hand."""
    label: str                  # "Left" or "Right"
    score: float                # Handedness confidence [0, 1]
    landmarks: np.ndarray       # shape (21, 3) float32 [x, y, z] in normalized image coords


def ensure_hand_model(model_path: Path = HAND_LANDMARKER_PATH) -> Path:
    if model_path.exists() and model_path.stat().st_size > 100_000:
        return model_path
    MODELS_CACHE_DIR.mkdir(parents=True, exist_ok=True)
    print(f"[HandExtractor] Downloading MediaPipe HandLandmarker model to {model_path}...")
    urllib.request.urlretrieve(HAND_LANDMARKER_URL, str(model_path))
    print("[HandExtractor] Download complete.")
    return model_path


def open_camera(cam_index: int = 0, width: int = 640, height: int = 480, fps: int = 30) -> cv2.VideoCapture:
    """Open webcam reliably on Windows by trying DirectShow, Media Foundation, then default backend."""
    indices = [cam_index] + ([1] if cam_index == 0 else [])
    backends = [cv2.CAP_DSHOW, cv2.CAP_MSMF, cv2.CAP_ANY] if os.name == "nt" else [cv2.CAP_ANY]
    for idx in indices:
        for backend in backends:
            cap = cv2.VideoCapture(idx, backend)
            if not cap.isOpened():
                cap.release()
                continue
            cap.set(cv2.CAP_PROP_FRAME_WIDTH, width)
            cap.set(cv2.CAP_PROP_FRAME_HEIGHT, height)
            cap.set(cv2.CAP_PROP_FPS, fps)
            ok, frm = cap.read()
            if ok and frm is not None:
                return cap
            cap.release()
    raise RuntimeError(
        f"Cannot open webcam {cam_index}. Connect a webcam (or close other apps using it) or test with `--demo-replay`."
    )


def preprocess_frame_for_hands(bgr_frame: np.ndarray, low_luma_thresh: float = 80.0) -> np.ndarray:
    """Apply gentle adaptive CLAHE on luminance only when the webcam scene is dim."""
    small = cv2.resize(bgr_frame, (160, 120), interpolation=cv2.INTER_AREA)
    mean_luma = float(cv2.cvtColor(small, cv2.COLOR_BGR2GRAY).mean())
    if mean_luma >= low_luma_thresh:
        return bgr_frame
    lab = cv2.cvtColor(bgr_frame, cv2.COLOR_BGR2LAB)
    l_ch, a_ch, b_ch = cv2.split(lab)
    clahe = cv2.createCLAHE(clipLimit=2.0, tileGridSize=(8, 8))
    l_eq = clahe.apply(l_ch)
    merged = cv2.merge((l_eq, a_ch, b_ch))
    return cv2.cvtColor(merged, cv2.COLOR_LAB2BGR)


class HandExtractor:
    """Extracts up to 2 hands (21 3D landmarks each) using MediaPipe Hands."""

    def __init__(
        self,
        max_num_hands: int = 2,
        min_detection_conf: float = 0.55,
        min_tracking_conf: float = 0.55,
    ):
        import mediapipe as mp

        self._backend = "tasks"
        self._mp = mp
        self._landmarker = None
        self._legacy_hands = None
        self._last_ts_ms = 0

        if hasattr(mp, "tasks") and hasattr(mp.tasks, "vision"):
            model_path = ensure_hand_model()
            model_bytes = model_path.read_bytes()
            base_options = mp.tasks.BaseOptions(model_asset_buffer=model_bytes)
            options = mp.tasks.vision.HandLandmarkerOptions(
                base_options=base_options,
                running_mode=mp.tasks.vision.RunningMode.VIDEO,
                num_hands=max_num_hands,
                min_hand_detection_confidence=min_detection_conf,
                min_hand_presence_confidence=min_detection_conf,
                min_tracking_confidence=min_tracking_conf,
            )
            # MediaPipe C++ runfiles check fails if cwd contains non-ASCII characters on Windows.
            orig_cwd = os.getcwd()
            os.chdir(tempfile.gettempdir())
            try:
                self._landmarker = mp.tasks.vision.HandLandmarker.create_from_options(options)
            finally:
                os.chdir(orig_cwd)
        elif hasattr(mp, "solutions") and hasattr(mp.solutions, "hands"):
            self._backend = "legacy"
            self._legacy_hands = mp.solutions.hands.Hands(
                static_image_mode=False,
                max_num_hands=max_num_hands,
                model_complexity=1,
                min_detection_confidence=min_detection_conf,
                min_tracking_confidence=min_tracking_conf,
            )
        else:
            raise RuntimeError("Installed mediapipe package has neither tasks.vision nor solutions.hands.")

    def extract(
        self,
        bgr_frame: np.ndarray,
        timestamp_ms: Optional[int] = None,
    ) -> Dict[str, Optional[HandObservation]]:
        """Extract Left and Right hand landmarks from a mirrored BGR frame.

        Note: Pass a horizontally-flipped (selfie-mirrored) frame so that:
          - User's physical Right hand is on the right side of the image and labeled 'Right'.
          - User's physical Left hand is on the left side of the image and labeled 'Left'.
        """
        hands: Dict[str, Optional[HandObservation]] = {"Left": None, "Right": None}
        enhanced = preprocess_frame_for_hands(bgr_frame)
        rgb = cv2.cvtColor(enhanced, cv2.COLOR_BGR2RGB)

        if self._backend == "tasks":
            if timestamp_ms is None:
                self._last_ts_ms += 33
                ts = self._last_ts_ms
            else:
                ts = max(int(timestamp_ms), self._last_ts_ms + 1)
                self._last_ts_ms = ts

            mp_image = self._mp.Image(image_format=self._mp.ImageFormat.SRGB, data=rgb)
            res = self._landmarker.detect_for_video(mp_image, ts)
            if not res.hand_landmarks:
                return hands

            for i, lms in enumerate(res.hand_landmarks):
                label = "Right"
                score = 1.0
                if res.handedness and i < len(res.handedness) and len(res.handedness[i]) > 0:
                    cat = res.handedness[i][0]
                    raw_label = getattr(cat, "category_name", None) or getattr(cat, "display_name", "Right")
                    # MediaPipe Tasks on mirrored selfie image reports "Left" for the hand on the left
                    # side of the image (user's physical left) or vice-versa depending on version;
                    # normalize by x-position if two hands collide on the same label.
                    label = "Left" if str(raw_label).lower().startswith("l") else "Right"
                    score = float(getattr(cat, "score", 1.0))

                arr = np.array([[lm.x, lm.y, lm.z] for lm in lms], dtype=np.float32)
                obs = HandObservation(label=label, score=score, landmarks=arr)
                if hands[label] is None or score > hands[label].score:
                    hands[label] = obs
                else:
                    other = "Right" if label == "Left" else "Left"
                    if hands[other] is None:
                        hands[other] = HandObservation(label=other, score=score, landmarks=arr)
            return hands

        res = self._legacy_hands.process(rgb)
        if not res.multi_hand_landmarks:
            return hands

        for i, hand_lms in enumerate(res.multi_hand_landmarks):
            label = "Right"
            score = 1.0
            if res.multi_handedness and i < len(res.multi_handedness):
                cls = res.multi_handedness[i].classification[0]
                label = "Left" if cls.label.lower().startswith("l") else "Right"
                score = float(cls.score)
            arr = np.array([[lm.x, lm.y, lm.z] for lm in hand_lms.landmark], dtype=np.float32)
            obs = HandObservation(label=label, score=score, landmarks=arr)
            if hands[label] is None or score > hands[label].score:
                hands[label] = obs
            else:
                other = "Right" if label == "Left" else "Left"
                if hands[other] is None:
                    hands[other] = HandObservation(label=other, score=score, landmarks=arr)
        return hands

    def close(self) -> None:
        if self._landmarker is not None:
            self._landmarker.close()
        if self._legacy_hands is not None:
            self._legacy_hands.close()
