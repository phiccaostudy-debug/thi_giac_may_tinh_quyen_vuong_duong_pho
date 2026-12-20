"""Body-centered spatio-temporal feature extraction for Upper-Body & Full-Body modes."""

from typing import Optional, Tuple
import numpy as np

from config import FULL_BODY_LANDMARKS, UPPER_BODY_LANDMARKS


def _angle_between(a: np.ndarray, b: np.ndarray, c: np.ndarray) -> float:
    """Return cosine of angle ABC in [-1, 1] (numerically smooth for neural nets)."""
    ba = a - b
    bc = c - b
    denom = (np.linalg.norm(ba) * np.linalg.norm(bc)) + 1e-6
    return float(np.clip(np.dot(ba, bc) / denom, -1.0, 1.0))


def _dist(a: np.ndarray, b: np.ndarray) -> float:
    return float(np.linalg.norm(a - b))


def normalize_pose_frame(
    landmarks_33: np.ndarray,
    mode: str = "upper_body",
    anchor_xy: Optional[Tuple[float, float]] = None,
) -> Tuple[np.ndarray, np.ndarray]:
    """
    Normalize a single frame of MediaPipe 33 landmarks (33, 3 or 4) into a
    body-centered, scale-invariant coordinate system.

    Returns:
        norm_selected: (N_joints, 3) normalized xyz for selected joints
        biomech: (K,) handcrafted biomechanical angles & distances
    """
    pts = np.asarray(landmarks_33[:, :3], dtype=np.float32)

    l_sh, r_sh = pts[11], pts[12]
    l_el, r_el = pts[13], pts[14]
    l_wr, r_wr = pts[15], pts[16]
    l_hip, r_hip = pts[23], pts[24]
    nose = pts[0]

    mid_sh = 0.5 * (l_sh + r_sh)
    mid_hip = 0.5 * (l_hip + r_hip)
    shoulder_w = max(float(np.linalg.norm(l_sh[:2] - r_sh[:2])), 0.08)
    torso_h = max(float(np.linalg.norm(mid_sh[:2] - mid_hip[:2])), 0.12)

    if mode == "upper_body":
        # Anchor slightly below mid-shoulder so torso lean/duck shifts are preserved
        # while removing camera distance & user height differences.
        # Use a fixed vertical torso reference blended with shoulder center (or calibrated anchor)
        # so leaning left/right and ducking remain clearly visible in coordinates!
        ax, ay = anchor_xy if anchor_xy is not None else (0.5, 0.52)
        anchor = np.array([ax, ay, mid_sh[2]], dtype=np.float32)
        scale = shoulder_w
        # Local body-relative coordinates for arms (invariant to body position in frame)
        body_origin = mid_sh
        sel_idx = UPPER_BODY_LANDMARKS
        norm_pts = (pts[sel_idx] - body_origin) / scale
        # Replace nose and shoulder xy with frame-anchored normalized deltas so lean & duck are super clear
        frame_mid_sh_xy = (mid_sh[:2] - anchor[:2]) / scale
        frame_nose_xy = (nose[:2] - anchor[:2]) / scale
    else:
        scale = max(torso_h, shoulder_w * 1.1)
        body_origin = mid_hip
        sel_idx = FULL_BODY_LANDMARKS
        norm_pts = (pts[sel_idx] - body_origin) / scale
        ax, ay = anchor_xy if anchor_xy is not None else (0.5, 0.58)
        anchor = np.array([ax, ay, mid_hip[2]], dtype=np.float32)
        frame_mid_sh_xy = (mid_sh[:2] - anchor[:2]) / scale
        frame_nose_xy = (nose[:2] - anchor[:2]) / scale

    # Clip extreme outliers from noisy MediaPipe detections
    norm_pts = np.clip(norm_pts, -4.0, 4.0)

    # Biomechanical descriptors (invariant and highly discriminative for combat actions)
    l_elbow_cos = _angle_between(l_sh, l_el, l_wr)
    r_elbow_cos = _angle_between(r_sh, r_el, r_wr)
    l_sh_cos = _angle_between(l_hip, l_sh, l_el)
    r_sh_cos = _angle_between(r_hip, r_sh, r_el)

    l_wr_rel = (l_wr - l_sh) / scale
    r_wr_rel = (r_wr - r_sh) / scale
    wrists_dist = _dist(l_wr, r_wr) / scale
    wrists_to_nose = 0.5 * (_dist(l_wr, nose) + _dist(r_wr, nose)) / scale
    sh_vec = (l_sh - r_sh) / scale
    torso_lean_x = float((mid_sh[0] - mid_hip[0]) / scale)
    nose_drop_y = float((nose[1] - mid_sh[1]) / scale)

    biomech = [
        l_elbow_cos, r_elbow_cos, l_sh_cos, r_sh_cos,
        float(l_wr_rel[0]), float(l_wr_rel[1]), float(l_wr_rel[2]),
        float(r_wr_rel[0]), float(r_wr_rel[1]), float(r_wr_rel[2]),
        wrists_dist, wrists_to_nose,
        torso_lean_x, nose_drop_y,
        float(frame_mid_sh_xy[0]), float(frame_mid_sh_xy[1]),
        float(frame_nose_xy[0]), float(frame_nose_xy[1]),
        float(sh_vec[1]),  # shoulder tilt
    ]

    if mode == "full_body":
        l_knee, r_knee = pts[25], pts[26]
        l_ank, r_ank = pts[27], pts[28]
        l_knee_cos = _angle_between(l_hip, l_knee, l_ank)
        r_knee_cos = _angle_between(r_hip, r_knee, r_ank)
        l_hip_cos = _angle_between(l_sh, l_hip, l_knee)
        r_hip_cos = _angle_between(r_sh, r_hip, r_knee)
        r_foot_lift = float((l_ank[1] - r_ank[1]) / scale)  # positive when right foot kicks up
        r_foot_fwd = float((l_ank[2] - r_ank[2]) / scale)   # positive when right foot thrusts forward
        r_foot_side = float((r_ank[0] - r_hip[0]) / scale)
        hip_drop = float((mid_hip[1] - anchor[1]) / scale)
        biomech.extend([
            l_knee_cos, r_knee_cos, l_hip_cos, r_hip_cos,
            r_foot_lift, r_foot_fwd, r_foot_side, hip_drop,
        ])

    return norm_pts.astype(np.float32), np.asarray(biomech, dtype=np.float32)


def extract_sequence_features(
    seq_landmarks_33: np.ndarray,
    mode: str = "upper_body",
    anchor_xy: Optional[Tuple[float, float]] = None,
) -> np.ndarray:
    """
    Convert a raw pose landmark sequence of shape (T, 33, 3 or 4) into a
    spatio-temporal feature matrix of shape (T, F):
      - Normalized joint coordinates P_t
      - First-order velocity V_t = P_t - P_{t-1}
      - Second-order acceleration A_t = V_t - V_{t-1}
      - Biomechanical joint angles, relative limb distances, and frame-anchored shifts
      - Temporal delta of biomechanical descriptors
    """
    T = seq_landmarks_33.shape[0]
    norm_list = []
    bio_list = []
    for t in range(T):
        n_pts, bio = normalize_pose_frame(seq_landmarks_33[t], mode=mode, anchor_xy=anchor_xy)
        norm_list.append(n_pts.reshape(-1))
        bio_list.append(bio)

    P = np.stack(norm_list, axis=0)      # (T, N*3)
    B = np.stack(bio_list, axis=0)       # (T, K)

    V = np.zeros_like(P)
    V[1:] = P[1:] - P[:-1]

    A = np.zeros_like(P)
    A[1:] = V[1:] - V[:-1]

    dB = np.zeros_like(B)
    dB[1:] = B[1:] - B[:-1]

    feats = np.concatenate([P, V, A, B, dB], axis=-1).astype(np.float32)
    return feats


def compute_motion_energy(seq_landmarks_33: np.ndarray, mode: str = "upper_body") -> float:
    """Compute scalar motion energy over the recent half of the window to suppress idle jitter."""
    T = seq_landmarks_33.shape[0]
    recent = seq_landmarks_33[max(0, T // 2):, :, :3]
    sel = UPPER_BODY_LANDMARKS if mode == "upper_body" else FULL_BODY_LANDMARKS
    pts = recent[:, sel, :]
    diffs = np.diff(pts, axis=0)
    if diffs.size == 0:
        return 0.0
    # Mean displacement magnitude of active joints per frame
    energy = float(np.mean(np.linalg.norm(diffs, axis=-1)))
    return energy


def get_feature_dim(mode: str = "upper_body") -> int:
    dummy = np.zeros((2, 33, 3), dtype=np.float32)
    dummy[:, 11, 0] = 0.6
    dummy[:, 12, 0] = 0.4
    dummy[:, 23, 1] = 0.8
    dummy[:, 24, 1] = 0.8
    return int(extract_sequence_features(dummy, mode=mode).shape[-1])
