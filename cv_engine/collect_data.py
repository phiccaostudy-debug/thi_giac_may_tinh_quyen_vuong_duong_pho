"""Interactive Webcam Dataset Collector for Topic 12: Quyen Vuong Duong Pho.

Record real 24-frame skeleton action sequences from your webcam for either:
  - upper_body (default laptop seated/standing mode)
  - full_body  (backup full-body standing mode)

Saved clips are automatically merged when running `python train.py --rebuild-data`.

Usage:
  python collect_data.py --mode upper_body --action JAB_LEFT --samples 15
  python collect_data.py --mode upper_body --all --samples 10
"""

import argparse
import time
from pathlib import Path
from typing import List

import cv2
import numpy as np

from config import (
    ACTION_BY_CODE,
    ACTION_CODES,
    DATA_DIR,
    DEFAULT_MODE,
    FULL_CONNECTIONS,
    MODES,
    SEQ_LEN,
    UPPER_CONNECTIONS,
)
from pose_extractor import PoseExtractor, open_camera


def draw_skeleton_mirrored(frame_mirror: np.ndarray, lms: np.ndarray, mode: str) -> None:
    h, w = frame_mirror.shape[:2]
    conns = UPPER_CONNECTIONS if mode == "upper_body" else FULL_CONNECTIONS
    pts = {}
    for idx in range(len(lms)):
        x = int((1.0 - lms[idx, 0]) * w)
        y = int(lms[idx, 1] * h)
        pts[idx] = (x, y)
    for a, b in conns:
        if a in pts and b in pts:
            cv2.line(frame_mirror, pts[a], pts[b], (0, 230, 180), 2)
    for idx in {i for pair in conns for i in pair}:
        cv2.circle(frame_mirror, pts[idx], 4, (255, 220, 40), -1)


def record_action(
    cap: cv2.VideoCapture,
    extractor: PoseExtractor,
    mode: str,
    action_code: str,
    num_samples: int,
    countdown_sec: float = 2.0,
) -> bool:
    spec = ACTION_BY_CODE[action_code]
    out_dir = DATA_DIR / f"raw_{mode}" / action_code
    out_dir.mkdir(parents=True, exist_ok=True)
    existing = len(list(out_dir.glob("*.npz")))

    print(f"\n[Collect] Mode={mode} | Action={action_code} ({spec.vi_name})")
    print(f"  Cue: {spec.upper_body_cue if mode == 'upper_body' else spec.full_body_cue}")
    print("  Press SPACE in camera window to start recording, S to skip action, Q to quit.")

    waiting = True
    sample_idx = 0
    recording = False
    countdown_end = 0.0
    clip: List[np.ndarray] = []

    while sample_idx < num_samples:
        ok, frame = cap.read()
        if not ok:
            break
        ts_ms = int(time.perf_counter() * 1000)
        lms = extractor.extract(frame, timestamp_ms=ts_ms)
        vis = cv2.flip(frame, 1)

        if lms is not None:
            draw_skeleton_mirrored(vis, lms, mode)

        # Overlay banner
        cv2.rectangle(vis, (0, 0), (vis.shape[1], 88), (20, 22, 32), -1)
        cv2.putText(
            vis,
            f"COLLECT [{mode.upper()}]  {action_code} ({sample_idx}/{num_samples})",
            (14, 30), cv2.FONT_HERSHEY_SIMPLEX, 0.72, (0, 240, 255), 2,
        )

        now = time.perf_counter()
        if waiting:
            cv2.putText(
                vis,
                "Press [SPACE] to record | [S] skip | [Q] quit",
                (14, 66), cv2.FONT_HERSHEY_SIMPLEX, 0.62, (230, 230, 230), 1,
            )
        elif not recording:
            rem = countdown_end - now
            if rem > 0:
                cv2.putText(
                    vis,
                    f"GET READY... {rem:.1f}s",
                    (14, 66), cv2.FONT_HERSHEY_SIMPLEX, 0.75, (0, 200, 255), 2,
                )
            else:
                recording = True
                clip = []
        else:
            if lms is not None:
                clip.append(lms.copy())
            cv2.putText(
                vis,
                f"RECORDING! Frame {len(clip)}/{SEQ_LEN}",
                (14, 66), cv2.FONT_HERSHEY_SIMPLEX, 0.75, (60, 80, 255), 2,
            )
            if len(clip) >= SEQ_LEN:
                arr = np.stack(clip[:SEQ_LEN], axis=0)
                fname = out_dir / f"clip_{existing + sample_idx:04d}.npz"
                np.savez_compressed(fname, landmarks=arr, action=action_code, mode=mode)
                print(f"  Saved {fname.name}")
                sample_idx += 1
                recording = False
                countdown_end = now + countdown_sec

        cv2.imshow("Quyen Vuong Duong Pho - Data Collector", vis)
        key = cv2.waitKey(1) & 0xFF
        if key in (ord("q"), 27):
            return False
        if key == ord("s"):
            return True
        if key == ord(" ") and waiting:
            waiting = False
            countdown_end = now + countdown_sec

    return True


def main() -> None:
    parser = argparse.ArgumentParser(description="Collect real webcam action sequences.")
    parser.add_argument("--mode", choices=MODES, default=DEFAULT_MODE)
    parser.add_argument("--action", choices=ACTION_CODES, default="PUNCH")
    parser.add_argument("--all", action="store_true", help="Record all 12 actions sequentially.")
    parser.add_argument("--samples", type=int, default=12)
    parser.add_argument("--camera", type=int, default=0)
    args = parser.parse_args()

    cap = open_camera(args.camera)

    extractor = PoseExtractor()
    actions = ACTION_CODES if args.all else [args.action]
    try:
        for act in actions:
            keep_going = record_action(cap, extractor, args.mode, act, args.samples)
            if not keep_going:
                break
    finally:
        extractor.close()
        cap.release()
        cv2.destroyAllWindows()
    print("\nData collection finished! Run `python train.py --mode", args.mode, "--rebuild-data` to retrain.")


if __name__ == "__main__":
    main()
