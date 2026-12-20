"""End-to-end verification tests for MediaPipe Hands 9 Static Hand Poses."""

import json
import socket
import time
import numpy as np

from config import ACTION_BY_CODE, DEFAULT_ARCH, DEFAULT_MODE, NUM_CLASSES
from hand_gesture_classifier import (
    HandGestureClassifier,
    PoseHoldTimer,
    detectCrossPlus,
    detectCrossX,
    isFist,
    isIndexOnly,
    isOpenPalm,
    isTwoFingerPose,
)


def _make_hand(
    cx: float = 0.5,
    cy: float = 0.5,
    scale: float = 1.0,
    fist: bool = False,
    open_palm: bool = False,
    index_only: bool = False,
    two_finger: bool = False,
    angle_rad: float = 0.0,
) -> np.ndarray:
    """Synthesize a clean 21-point hand landmark array (21, 3) for unit testing."""
    pts = np.zeros((21, 3), dtype=np.float32)
    pts[0] = [0.0, 0.10, 0.0]

    # Thumb (1..4)
    pts[1] = [-0.04, 0.07, 0.0]
    pts[2] = [-0.06, 0.04, 0.0]
    pts[3] = [-0.08, 0.01, 0.0]
    pts[4] = [-0.11, -0.02, 0.0] if open_palm else [-0.02, 0.03, 0.0]

    # 4 fingers (index=5..8, middle=9..12, ring=13..16, pinky=17..20)
    x_offsets = [-0.04, -0.015, 0.015, 0.04]
    for f_idx, x_off in enumerate(x_offsets):
        base = 5 + f_idx * 4
        pts[base] = [x_off, 0.0, 0.0]
        is_ext = (
            open_palm
            or (index_only and f_idx == 0)
            or (two_finger and f_idx in (0, 1))
        )
        if is_ext:
            pts[base + 1] = [x_off, -0.045, 0.0]
            pts[base + 2] = [x_off, -0.080, 0.0]
            pts[base + 3] = [x_off, -0.115, 0.0]
        else:
            pts[base + 1] = [x_off, -0.03, 0.0]
            pts[base + 2] = [x_off, 0.00, 0.0]
            pts[base + 3] = [x_off, 0.02, 0.0]

    pts[:, :2] *= scale
    if abs(angle_rad) > 1e-5:
        c, s = np.cos(angle_rad), np.sin(angle_rad)
        rot = np.array([[c, -s], [s, c]], dtype=np.float32)
        pts[:, :2] = pts[:, :2] @ rot.T

    pts[:, 0] += cx
    pts[:, 1] += cy
    return pts


def test_all() -> None:
    print("=== 1. Testing 21-point static hand geometry primitives ===")
    fist_h = _make_hand(fist=True)
    palm_h = _make_hand(open_palm=True)
    idx_h = _make_hand(index_only=True)
    two_h = _make_hand(two_finger=True)

    assert isFist(fist_h) and not isOpenPalm(fist_h), "Fist check failed!"
    assert isOpenPalm(palm_h) and not isFist(palm_h), "OpenPalm check failed!"
    assert isIndexOnly(idx_h) and not isTwoFingerPose(idx_h), "IndexOnly check failed!"
    assert isTwoFingerPose(two_h) and not isIndexOnly(two_h), "TwoFingerPose check failed!"

    r_plus = _make_hand(cx=0.55, cy=0.50, open_palm=True, angle_rad=0.0)
    l_plus = _make_hand(cx=0.45, cy=0.50, open_palm=True, angle_rad=np.pi / 2.0)
    assert detectCrossPlus(l_plus, r_plus), "detectCrossPlus failed!"

    l_x = _make_hand(cx=0.48, cy=0.50, open_palm=True, angle_rad=0.65)
    r_x = _make_hand(cx=0.52, cy=0.50, open_palm=True, angle_rad=-0.65)
    assert detectCrossX(l_x, r_x), "detectCrossX failed!"
    print("  isFist, isOpenPalm, isIndexOnly, isTwoFingerPose, detectCrossPlus, detectCrossX OK!")

    print("\n=== 2. Testing all 9 static hand poses in HandGestureClassifier ===")
    clf = HandGestureClassifier(smooth_alpha=1.0)

    # 0. IDLE: both fists
    idx, _, _, _, _ = clf.classify({"Left": _make_hand(0.35, 0.50, fist=True), "Right": _make_hand(0.65, 0.50, fist=True)})
    assert idx == ACTION_BY_CODE["IDLE"].idx, "IDLE failed!"

    # 1. MOVE_FORWARD: Right fist + Left open/index
    idx, _, _, _, _ = clf.classify({"Left": _make_hand(0.35, 0.50, index_only=True), "Right": _make_hand(0.65, 0.50, fist=True)})
    assert idx == ACTION_BY_CODE["MOVE_FORWARD"].idx, "MOVE_FORWARD (index) failed!"
    idx, _, _, _, _ = clf.classify({"Left": _make_hand(0.35, 0.50, open_palm=True), "Right": _make_hand(0.65, 0.50, fist=True)})
    assert idx == ACTION_BY_CODE["MOVE_FORWARD"].idx, "MOVE_FORWARD (palm) failed!"

    # 2. MOVE_BACK: Left fist + Right open/index
    idx, _, _, _, _ = clf.classify({"Left": _make_hand(0.35, 0.50, fist=True), "Right": _make_hand(0.65, 0.50, index_only=True)})
    assert idx == ACTION_BY_CODE["MOVE_BACK"].idx, "MOVE_BACK (index) failed!"
    idx, _, _, _, _ = clf.classify({"Left": _make_hand(0.35, 0.50, fist=True), "Right": _make_hand(0.65, 0.50, open_palm=True)})
    assert idx == ACTION_BY_CODE["MOVE_BACK"].idx, "MOVE_BACK (palm) failed!"

    # 3. JUMP: Both open palms pointing UP
    idx, _, _, _, _ = clf.classify({"Left": _make_hand(0.35, 0.45, open_palm=True), "Right": _make_hand(0.65, 0.45, open_palm=True)})
    assert idx == ACTION_BY_CODE["JUMP"].idx, "JUMP failed!"

    # 4. PUNCH: Right index-only (Left open) OR Right fist high (Left lowered/absent)
    idx, _, _, _, _ = clf.classify({"Left": _make_hand(0.35, 0.60, open_palm=True), "Right": _make_hand(0.65, 0.45, index_only=True)})
    assert idx == ACTION_BY_CODE["PUNCH"].idx, "PUNCH (right index) failed!"
    idx, _, _, _, _ = clf.classify({"Left": None, "Right": _make_hand(0.65, 0.35, fist=True)})
    assert idx == ACTION_BY_CODE["PUNCH"].idx, "PUNCH (right fist high) failed!"

    # 5. KICK: Left 2-finger V/Sword
    idx, _, _, _, _ = clf.classify({"Left": _make_hand(0.35, 0.50, two_finger=True), "Right": _make_hand(0.65, 0.50, fist=True)})
    assert idx == ACTION_BY_CODE["KICK"].idx, "KICK failed!"

    # 6. SPECIAL_BEAM: '+' cross
    idx, _, _, _, _ = clf.classify({"Left": l_plus, "Right": r_plus})
    assert idx == ACTION_BY_CODE["SPECIAL_BEAM"].idx, "SPECIAL_BEAM failed!"

    # 7. BLOCK: 'X' cross
    idx, _, _, _, _ = clf.classify({"Left": l_x, "Right": r_x})
    assert idx == ACTION_BY_CODE["BLOCK"].idx, "BLOCK failed!"

    # 8. DUCK: Both open palms pointing DOWN
    idx, _, _, _, _ = clf.classify({
        "Left": _make_hand(0.35, 0.55, open_palm=True, angle_rad=np.pi),
        "Right": _make_hand(0.65, 0.55, open_palm=True, angle_rad=np.pi),
    })
    assert idx == ACTION_BY_CODE["DUCK"].idx, "DUCK failed!"
    print(f"  All {NUM_CLASSES} static hand poses verified OK!")

    print("\n=== 3. Testing PoseHoldTimer (Hold-to-Trigger & Cooldown) ===")
    ht = PoseHoldTimer()
    punch_idx = ACTION_BY_CODE["PUNCH"].idx
    e0 = ht.update(punch_idx, 0.92, now=1.00)
    e1 = ht.update(punch_idx, 0.92, now=1.08)   # < 0.14s hold_sec
    e2 = ht.update(punch_idx, 0.92, now=1.16)   # >= 0.14s hold_sec -> triggers!
    e3 = ht.update(punch_idx, 0.92, now=1.20)   # inside cooldown -> blocked!
    assert (not e0.triggered_now) and (not e1.triggered_now) and e2.triggered_now and (not e3.triggered_now), "PoseHoldTimer failed!"
    print("  Hold-to-Trigger (140ms) and cooldown verified OK!")

    print("\n=== 4. Testing UDP JSON packet round-trip (Python -> Godot format) ===")
    srv = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    srv.bind(("127.0.0.1", 0))
    test_port = srv.getsockname()[1]
    srv.settimeout(2.0)

    cli = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    payload = {
        "status": "OK",
        "action": "SPECIAL_BEAM", "action_idx": 6, "vi_name": "Chiêu Điện Quang (+)",
        "confidence": 0.96, "sustained": False, "triggered": True, "hold_progress": 1.0,
        "mode": DEFAULT_MODE, "arch": DEFAULT_ARCH, "fps": 30.0, "latency_ms": 2.1,
        "timestamp": time.time(),
    }
    cli.sendto(json.dumps(payload).encode("utf-8"), ("127.0.0.1", test_port))
    data, _ = srv.recvfrom(4096)
    got = json.loads(data.decode("utf-8"))
    cli.close()
    srv.close()
    assert got["action"] == "SPECIAL_BEAM" and got["arch"] == "static_21pt"
    print("  UDP JSON bridge verified OK!")
    print("\nALL END-TO-END STATIC HAND POSE TESTS PASSED!")


if __name__ == "__main__":
    test_all()
