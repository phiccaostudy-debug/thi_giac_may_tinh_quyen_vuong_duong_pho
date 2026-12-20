"""Real-Time MediaPipe Hands (21-Point) Static Pose Controller -> UDP Bridge to Godot 4.7.

Features:
  - Dedicated background camera capture thread (never blocks inference/game FPS)
  - MediaPipe Hands tracking (max_num_hands = 2, Left & Right handedness)
  - Static hand-pose classification (no velocity/motion required) + PoseHoldTimer
  - Streams JSON combat commands via UDP (127.0.0.1:5055) and PiP JPEG preview (127.0.0.1:5056)
  - PiP overlay shows 21-point hand skeletons, POSE DETECTED label, and hold progress bar
  - Graceful fallback when no webcam is available (sends NO_CAMERA status and exits cleanly)

Usage:
  python realtime_controller.py
  python realtime_controller.py --embedded          # Auto-started by Godot (no OpenCV window, streams PiP)
  python realtime_controller.py --demo-replay       # Test UDP bridge without webcam
"""

import argparse
import json
import socket
import threading
import time
from typing import Dict, Optional, Tuple

import cv2
import numpy as np

from config import (
    ACTION_BY_IDX,
    ACTION_CODES,
    DEFAULT_ARCH,
    DEFAULT_MODE,
    HAND_CONNECTIONS,
    UDP_HOST,
    UDP_PORT,
)
from hand_gesture_classifier import (
    HandBox,
    HandGestureClassifier,
    PoseHoldTimer,
    isFist,
    isIndexOnly,
    isOpenPalm,
    isTwoFingerPose,
)

PREVIEW_PORT = 5056
CONTROL_PORT = 5057


class ThreadedCamera:
    """Reads webcam frames on a dedicated daemon thread so capture I/O never stalls inference."""

    def __init__(self, cap: cv2.VideoCapture):
        self._cap = cap
        self._lock = threading.Lock()
        self._frame: Optional[np.ndarray] = None
        self._ok = False
        self._stopped = False
        self._thread = threading.Thread(target=self._reader_loop, daemon=True)
        self._thread.start()

    def _reader_loop(self) -> None:
        while not self._stopped:
            ok, frm = self._cap.read()
            with self._lock:
                self._ok = ok
                if ok and frm is not None:
                    self._frame = frm
            if not ok:
                time.sleep(0.015)

    def read(self) -> Tuple[bool, Optional[np.ndarray]]:
        with self._lock:
            if not self._ok or self._frame is None:
                return False, None
            return True, self._frame.copy()

    def release(self) -> None:
        self._stopped = True
        self._thread.join(timeout=1.0)
        self._cap.release()


def _hand_state_tag(pts: np.ndarray) -> str:
    if isFist(pts):
        return "FIST"
    if isOpenPalm(pts):
        return "PALM"
    if isTwoFingerPose(pts):
        return "2-FINGER"
    if isIndexOnly(pts):
        return "INDEX"
    return "HAND"


def draw_hands_overlay(
    vis: np.ndarray,
    hands: Dict[str, Optional[np.ndarray]],
    boxes: Dict[str, Optional[HandBox]],
    pose_label: str = "",
    hold_progress: float = 0.0,
    compact: bool = False,
) -> np.ndarray:
    """Draw 21-point hand skeletons, POSE DETECTED label, and hold progress bar."""
    h, w = vis.shape[:2]

    palette = {
        "Left":  ((255, 200, 50),  (255, 235, 120)),
        "Right": ((60, 235, 150),  (140, 255, 200)),
    }
    for side in ("Left", "Right"):
        pts_arr = hands.get(side)
        box = boxes.get(side)
        if pts_arr is None:
            continue
        line_col, joint_col = palette[side]
        px_pts = [(int(pts_arr[i, 0] * w), int(pts_arr[i, 1] * h)) for i in range(len(pts_arr))]

        for a, b in HAND_CONNECTIONS:
            cv2.line(vis, px_pts[a], px_pts[b], line_col, 2, cv2.LINE_AA)
        for i, (px, py) in enumerate(px_pts):
            r = 5 if i in (0, 4, 8, 12, 16, 20) else 3
            cv2.circle(vis, (px, py), r, joint_col, -1, cv2.LINE_AA)

        if box is not None and not compact:
            x1, y1 = int(box.x_min * w), int(box.y_min * h)
            x2, y2 = int(box.x_max * w), int(box.y_max * h)
            cv2.rectangle(vis, (x1, y1), (x2, y2), line_col, 1)
            cv2.putText(vis, f"{side[0]}: {_hand_state_tag(pts_arr)}", (x1, max(18, y1 - 6)), cv2.FONT_HERSHEY_SIMPLEX, 0.45, line_col, 2)

    if compact:
        cv2.rectangle(vis, (0, h - 30), (w, h), (14, 18, 28), -1)
        if pose_label:
            cv2.putText(vis, f"POSE: {pose_label}", (6, h - 11), cv2.FONT_HERSHEY_SIMPLEX, 0.43, (90, 245, 175), 1, cv2.LINE_AA)
        # Hold progress bar at very bottom of PiP
        bar_w = int(max(0.0, min(1.0, hold_progress)) * w)
        cv2.rectangle(vis, (0, h - 5), (w, h), (35, 42, 58), -1)
        if bar_w > 0:
            bar_col = (0, 235, 140) if hold_progress >= 0.99 else (0, 195, 255)
            cv2.rectangle(vis, (0, h - 5), (bar_w, h), bar_col, -1)

    return vis


def draw_hands_hud(
    vis: np.ndarray,
    hands: Dict[str, Optional[np.ndarray]],
    boxes: Dict[str, Optional[HandBox]],
    probs: np.ndarray,
    pose_code: str,
    hold_progress: float,
    last_trigger_text: str,
    last_trigger_age: float,
    fps: float,
    latency_ms: float,
) -> np.ndarray:
    h, w = vis.shape[:2]
    panel_w = 215
    cam_w = w - panel_w

    cam_region = vis[:, :cam_w].copy()
    draw_hands_overlay(cam_region, hands, boxes, pose_label=pose_code, hold_progress=hold_progress, compact=False)
    vis[:, :cam_w] = cam_region

    cv2.rectangle(vis, (0, 0), (w, 64), (16, 18, 28), -1)
    cv2.putText(
        vis,
        "QUYEN VUONG CV | STATIC HAND POSES (21-PT x 2)",
        (12, 24), cv2.FONT_HERSHEY_SIMPLEX, 0.54, (0, 230, 140), 2,
    )
    cv2.putText(
        vis,
        f"FPS: {fps:4.1f} | Lat: {latency_ms:4.1f}ms | POSE: {pose_code} ({int(hold_progress * 100)}%) | [R] Reset [Q] Quit",
        (12, 50), cv2.FONT_HERSHEY_SIMPLEX, 0.42, (215, 220, 235), 1,
    )

    overlay = vis.copy()
    cv2.rectangle(overlay, (w - panel_w, 64), (w, h), (14, 16, 24), -1)
    cv2.addWeighted(overlay, 0.72, vis, 0.28, 0, vis)

    top_y_panel = 84
    for idx, code in enumerate(ACTION_CODES):
        p = float(probs[idx])
        y = top_y_panel + idx * 30
        bar_w = int(p * 110)
        color = (0, 220, 130) if p > 0.65 else (70, 160, 255)
        cv2.putText(vis, code[:12], (w - panel_w + 8, y + 12), cv2.FONT_HERSHEY_SIMPLEX, 0.39, (220, 225, 235), 1)
        cv2.rectangle(vis, (w - 118, y + 2), (w - 8, y + 15), (45, 50, 65), -1)
        cv2.rectangle(vis, (w - 118, y + 2), (w - 118 + bar_w, y + 15), color, -1)

    if last_trigger_text and last_trigger_age < 1.1:
        cv2.rectangle(vis, (12, h - 66), (w - panel_w - 12, h - 14), (25, 95, 220), -1)
        cv2.putText(
            vis,
            f"ACTION: {last_trigger_text}",
            (22, h - 32), cv2.FONT_HERSHEY_SIMPLEX, 0.72, (255, 255, 255), 2,
        )

    return vis


def run_demo_replay(host: str, port: int, loops: int = 2) -> None:
    """Stream synthetic 9-action static hand-pose sequence -> UDP to Godot without webcam."""
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    combo_script = [1, 2, 3, 4, 4, 5, 7, 8, 6, 0]
    print(f"[DemoReplay] Streaming {len(combo_script) * loops} Static Hand Poses -> UDP {host}:{port}")
    for lp in range(loops):
        for act_idx in combo_script:
            spec = ACTION_BY_IDX[act_idx]
            payload = {
                "status": "OK",
                "action": spec.code,
                "action_idx": act_idx,
                "vi_name": spec.vi_name,
                "confidence": 0.95,
                "sustained": spec.is_sustained,
                "triggered": True,
                "hold_progress": 1.0,
                "mode": DEFAULT_MODE,
                "arch": DEFAULT_ARCH,
                "fps": 30.0,
                "latency_ms": 2.1,
                "timestamp": time.time(),
            }
            sock.sendto(json.dumps(payload).encode("utf-8"), (host, port))
            print(f"  Loop {lp + 1} | SENT={spec.code:15s} ({spec.vi_name}) [UDP]")
            time.sleep(0.55)
    sock.close()
    print("[DemoReplay] Done.")


def _send_status(sock: socket.socket, host: str, port: int, status: str, message: str) -> None:
    payload = {
        "status": status,
        "message": message,
        "action": "IDLE",
        "action_idx": 0,
        "vi_name": "Thế thủ",
        "confidence": 0.0,
        "sustained": True,
        "triggered": False,
        "hold_progress": 0.0,
        "mode": DEFAULT_MODE,
        "arch": DEFAULT_ARCH,
        "fps": 0.0,
        "latency_ms": 0.0,
        "timestamp": time.time(),
    }
    sock.sendto(json.dumps(payload).encode("utf-8"), (host, port))


def main() -> None:
    parser = argparse.ArgumentParser(description="Real-time MediaPipe Hands Static Pose controller for Quyen Vuong Duong Pho.")
    parser.add_argument("--camera", type=int, default=0)
    parser.add_argument("--host", default=UDP_HOST)
    parser.add_argument("--port", type=int, default=UDP_PORT)
    parser.add_argument("--preview-port", type=int, default=PREVIEW_PORT)
    parser.add_argument("--control-port", type=int, default=CONTROL_PORT)
    parser.add_argument("--embedded", action="store_true", help="Run headless and stream PiP preview to Godot.")
    parser.add_argument("--demo-replay", action="store_true", help="Test UDP bridge without webcam.")
    parser.add_argument("--no-window", action="store_true", help="Headless mode (no OpenCV window).")
    args = parser.parse_args()

    if args.demo_replay:
        run_demo_replay(args.host, args.port)
        return

    from hand_extractor import HandExtractor, open_camera

    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    ctrl_sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        ctrl_sock.bind((args.host, args.control_port))
        ctrl_sock.setblocking(False)
    except OSError:
        pass

    try:
        raw_cap = open_camera(args.camera)
    except RuntimeError as exc:
        print(f"[CV Hands] {exc}")
        _send_status(sock, args.host, args.port, "NO_CAMERA", "Khong tim thay webcam — Choi bang Ban phim")
        sock.close()
        ctrl_sock.close()
        return

    cam = ThreadedCamera(raw_cap)
    extractor = HandExtractor(max_num_hands=2, min_detection_conf=0.55, min_tracking_conf=0.55)
    classifier = HandGestureClassifier()
    hold_timer = PoseHoldTimer()

    probs = np.zeros(len(ACTION_CODES), dtype=np.float32)
    probs[0] = 1.0
    smoothed_hands: Dict[str, Optional[np.ndarray]] = {"Left": None, "Right": None}
    hand_boxes: Dict[str, Optional[HandBox]] = {"Left": None, "Right": None}

    last_trigger_text = ""
    last_trigger_ts = 0.0
    fps_smooth = 30.0
    prev_frame_t = time.perf_counter()
    last_heartbeat = 0.0
    last_preview_ts = 0.0
    failed_reads = 0
    headless = args.no_window or args.embedded

    print(f"[CV Hands] Running Static Hand Poses (embedded={args.embedded}) -> UDP {args.host}:{args.port}")
    try:
        while True:
            try:
                cmd_bytes, _ = ctrl_sock.recvfrom(256)
                cmd = cmd_bytes.decode("utf-8", errors="ignore").strip().upper()
                if cmd == "QUIT":
                    print("[CV Hands] Received QUIT from Godot. Releasing camera...")
                    break
                elif cmd == "RESET":
                    classifier.reset()
                    hold_timer.reset()
            except BlockingIOError:
                pass
            except OSError:
                pass

            t_frame_start = time.perf_counter()
            ok, frame = cam.read()
            if not ok or frame is None:
                failed_reads += 1
                if failed_reads > 120:
                    _send_status(sock, args.host, args.port, "NO_CAMERA", "Mat ket noi webcam — Choi bang Ban phim")
                    break
                time.sleep(0.01)
                continue
            failed_reads = 0

            dt = max(t_frame_start - prev_frame_t, 1e-4)
            prev_frame_t = t_frame_start
            fps_smooth = 0.85 * fps_smooth + 0.15 * (1.0 / dt)

            mirrored = cv2.flip(frame, 1)
            obs = extractor.extract(mirrored, timestamp_ms=int(t_frame_start * 1000))
            raw_hands: Dict[str, Optional[np.ndarray]] = {"Left": None, "Right": None}
            for side in ("Left", "Right"):
                hand_obs = obs.get(side)
                if hand_obs is not None:
                    raw_hands[side] = hand_obs.landmarks

            raw_idx, raw_conf, probs, smoothed_hands, hand_boxes = classifier.classify(raw_hands)
            ev = hold_timer.update(raw_idx, raw_conf, now=t_frame_start)
            latency_ms = (time.perf_counter() - t_frame_start) * 1000.0

            should_send = ev.triggered_now or (t_frame_start - last_heartbeat >= 0.12)
            if should_send:
                last_heartbeat = t_frame_start
                payload = {
                    "status": "OK",
                    "action": ev.action_code,
                    "action_idx": ev.action_idx,
                    "vi_name": ev.vi_name,
                    "confidence": round(ev.confidence, 4),
                    "sustained": ev.is_sustained,
                    "triggered": ev.triggered_now,
                    "hold_progress": round(ev.hold_progress, 2),
                    "mode": DEFAULT_MODE,
                    "arch": DEFAULT_ARCH,
                    "fps": round(fps_smooth, 1),
                    "latency_ms": round(latency_ms, 2),
                    "timestamp": time.time(),
                }
                sock.sendto(json.dumps(payload).encode("utf-8"), (args.host, args.port))

            if ev.triggered_now and ev.action_idx != 0:
                last_trigger_text = f"{ev.action_code} ({ev.confidence * 100:.0f}%)"
                last_trigger_ts = t_frame_start

            # Stream compact PiP JPEG preview (~18 FPS) to Godot HUD
            if t_frame_start - last_preview_ts >= 0.055:
                last_preview_ts = t_frame_start
                pip = cv2.resize(mirrored, (240, 180), interpolation=cv2.INTER_AREA)
                draw_hands_overlay(
                    pip, smoothed_hands, hand_boxes,
                    pose_label=ev.action_code,
                    hold_progress=ev.hold_progress,
                    compact=True,
                )
                # pyrefly: ignore[unnecessary-type-conversion]
                ok_enc, jpg = cv2.imencode(".jpg", pip, [int(cv2.IMWRITE_JPEG_QUALITY), 65])
                if ok_enc:
                    data = jpg.tobytes()
                    if len(data) < 60000:
                        sock.sendto(data, (args.host, args.preview_port))

            if not headless:
                vis = draw_hands_hud(
                    mirrored,
                    smoothed_hands,
                    hand_boxes,
                    probs,
                    ev.action_code,
                    ev.hold_progress,
                    last_trigger_text,
                    t_frame_start - last_trigger_ts,
                    fps_smooth,
                    latency_ms,
                )
                cv2.imshow("Quyen Vuong Duong Pho - Static Hand Poses", vis)
                key = cv2.waitKey(1) & 0xFF
                if key in (ord("q"), 27):
                    break
                elif key == ord("r"):
                    classifier.reset()
                    hold_timer.reset()
                    last_trigger_text = "RESET"
                    last_trigger_ts = t_frame_start
            else:
                time.sleep(0.002)
    finally:
        cam.release()
        extractor.close()
        sock.close()
        ctrl_sock.close()
        if not headless:
            cv2.destroyAllWindows()


if __name__ == "__main__":
    main()
