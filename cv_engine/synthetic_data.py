"""Biomechanical kinematic sequence generator for the 9 Street Fighter + Ultraman gestures.

Coordinate convention matches raw (unflipped) MediaPipe Pose facing the camera:
  - User's RIGHT side (12=R_sh, 14=R_el, 16=R_wr, 24,26,28): smaller x (~0.40)
  - User's LEFT  side (11=L_sh, 13=L_el, 15=L_wr, 23,25,27): larger  x (~0.60)
  - y increases downward (0=top, 1=bottom)
  - z negative = closer to camera (punching forward), z positive = pushed/pulled backward!

Neutral Guard (IDLE): Both forearms raised PARALLEL pointing UP toward the sky with clenched fists!
"""

from typing import Dict, List, Tuple
import numpy as np

from config import ACTION_CODES, DATA_DIR, NUM_CLASSES, SEQ_LEN
from features import compute_motion_energy, extract_sequence_features


def _bell_curve(t: np.ndarray, center: float, width: float) -> np.ndarray:
    return np.exp(-0.5 * ((t - center) / max(width, 1e-3)) ** 2)


def _step_hold(t: np.ndarray, start: float, rise: float = 0.14) -> np.ndarray:
    return 1.0 / (1.0 + np.exp(-(t - start) / max(rise * 0.35, 1e-3)))


def _base_skeleton(rng: np.random.Generator, mode: str) -> np.ndarray:
    """Neutral parallel-upward double-fist fighting guard (Thế thủ hai tay song song giơ lên trời)."""
    sk = np.zeros((33, 3), dtype=np.float32)

    cx = 0.50 + rng.uniform(-0.07, 0.07)
    if mode == "upper_body":
        sh_w = rng.uniform(0.18, 0.27)
        sh_y = rng.uniform(0.46, 0.58)
        head_h = sh_w * rng.uniform(0.72, 0.92)
        torso_h = sh_w * rng.uniform(1.45, 1.75)
        arm_u = sh_w * rng.uniform(0.76, 0.92)
        arm_l = sh_w * rng.uniform(0.72, 0.88)
    else:
        sh_w = rng.uniform(0.11, 0.17)
        sh_y = rng.uniform(0.25, 0.35)
        head_h = sh_w * rng.uniform(0.72, 0.92)
        torso_h = sh_w * rng.uniform(1.55, 1.85)
        arm_u = sh_w * rng.uniform(0.78, 0.94)
        arm_l = sh_w * rng.uniform(0.74, 0.90)

    hw = sh_w * 0.5
    hip_y = sh_y + torso_h
    hip_hw = hw * rng.uniform(0.72, 0.88)

    # Head & Torso
    sk[0] = [cx, sh_y - head_h, -0.04]
    sk[11] = [cx + hw, sh_y, 0.0]            # Left shoulder
    sk[12] = [cx - hw, sh_y, 0.0]            # Right shoulder
    sk[23] = [cx + hip_hw, hip_y, 0.02]      # Left hip
    sk[24] = [cx - hip_hw, hip_y, 0.02]      # Right hip

    # Parallel upright guard: elbows forward at shoulder/chest height, fists pointing straight UP parallel!
    sk[13] = [cx + hw * 1.12, sh_y + arm_u * 0.30, -0.14]           # Left elbow
    sk[14] = [cx - hw * 1.12, sh_y + arm_u * 0.30, -0.14]           # Right elbow
    sk[15] = [cx + hw * 1.05, sh_y - arm_l * 0.65, -0.16]           # Left fist pointing UP
    sk[16] = [cx - hw * 1.05, sh_y - arm_l * 0.65, -0.16]           # Right fist pointing UP

    # Legs
    leg_u = torso_h * 0.78
    leg_l = torso_h * 0.75
    sk[25] = [cx + hip_hw * 1.15, hip_y + leg_u, -0.02]
    sk[26] = [cx - hip_hw * 1.15, hip_y + leg_u, -0.02]
    sk[27] = [cx + hip_hw * 1.25, hip_y + leg_u + leg_l, 0.01]
    sk[28] = [cx - hip_hw * 1.25, hip_y + leg_u + leg_l, 0.01]

    return sk


def _sync_tips(seq: np.ndarray) -> None:
    seq[:, 17] = seq[:, 15] + np.array([0.016, -0.025, -0.020], dtype=np.float32)
    seq[:, 19] = seq[:, 15] + np.array([-0.016, -0.030, -0.025], dtype=np.float32)
    seq[:, 18] = seq[:, 16] + np.array([-0.016, -0.025, -0.020], dtype=np.float32)
    seq[:, 20] = seq[:, 16] + np.array([0.016, -0.030, -0.025], dtype=np.float32)
    seq[:, 29] = seq[:, 27] + np.array([0.0, 0.015, 0.035], dtype=np.float32)
    seq[:, 31] = seq[:, 27] + np.array([0.0, 0.015, -0.055], dtype=np.float32)
    seq[:, 30] = seq[:, 28] + np.array([0.0, 0.015, 0.035], dtype=np.float32)
    seq[:, 32] = seq[:, 28] + np.array([0.0, 0.015, -0.055], dtype=np.float32)


def generate_single_sequence(action_idx: int, mode: str, rng: np.random.Generator, seq_len: int = SEQ_LEN) -> np.ndarray:
    """Generate one (T, 33, 3) sequence matching our 9-gesture Street Fighter + Ultraman design."""
    base = _base_skeleton(rng, mode)
    sh_w = float(np.linalg.norm(base[11, :2] - base[12, :2]))
    seq = np.repeat(base[None, :, :], seq_len, axis=0)
    t = np.linspace(0.0, 1.0, seq_len, dtype=np.float32)

    peak_t = rng.uniform(0.32, 0.68)
    width = rng.uniform(0.11, 0.21)
    amp = rng.uniform(0.82, 1.24)

    # Natural breathing bob
    breath = 0.012 * sh_w * np.sin(2 * np.pi * rng.uniform(0.6, 1.5) * t + rng.uniform(0, 6.28))
    seq[:, :, 1] += breath[:, None]

    env = _bell_curve(t, peak_t, width) * amp
    code = ACTION_CODES[action_idx]

    if code == "IDLE":
        # Upright parallel double-fist guard (or slightly lower relaxed guard) with subtle sway
        sway = rng.uniform(-0.07, 0.07) * sh_w * np.sin(2 * np.pi * rng.uniform(0.4, 1.1) * t + rng.uniform(0, 6))
        seq[:, :, 0] += sway[:, None]
        if rng.random() < 0.35:
            # Slightly relaxed fists near chin/chest
            drop = rng.uniform(0.10, 0.38) * sh_w
            seq[:, [15, 16], 1] += drop
            seq[:, [13, 14], 1] += drop * 0.45
        if rng.random() < 0.30:
            # Tiny idle hand jitter (teaches model not to false trigger)
            fidget = _bell_curve(t, rng.uniform(0.2, 0.8), 0.18) * rng.uniform(0.04, 0.10) * sh_w
            hand = 15 if rng.random() < 0.5 else 16
            seq[:, hand, 0] += fidget * rng.choice([-1.0, 1.0])
            seq[:, hand, 1] += fidget * rng.choice([-1.0, 1.0])

    elif code == "MOVE_FORWARD":
        # Left arm (13, 15) pushed/pulled BACKWARD (+z, back behind left shoulder) while right stays in guard!
        hold = _step_hold(t, rng.uniform(0.08, 0.34)) * amp if rng.random() < 0.7 else env
        seq[:, 15, 2] += hold * (0.38 + 0.30 * sh_w)   # Left wrist pulled back (+z)
        seq[:, 13, 2] += hold * (0.30 + 0.24 * sh_w)   # Left elbow pulled back (+z)
        seq[:, 15, 0] += hold * (0.28 * sh_w)          # Opens slightly outward left
        seq[:, 15, 1] += hold * (0.26 * sh_w)          # Tilts back/slightly down
        seq[:, 13, 0] += hold * (0.22 * sh_w)
        seq[:, 11, 2] += hold * (0.10 * sh_w)          # Left shoulder turns slightly back

    elif code == "MOVE_BACK":
        # Right arm (14, 16) pushed/pulled BACKWARD (+z, back behind right shoulder) while left stays in guard!
        hold = _step_hold(t, rng.uniform(0.08, 0.34)) * amp if rng.random() < 0.7 else env
        seq[:, 16, 2] += hold * (0.38 + 0.30 * sh_w)   # Right wrist pulled back (+z)
        seq[:, 14, 2] += hold * (0.30 + 0.24 * sh_w)   # Right elbow pulled back (+z)
        seq[:, 16, 0] -= hold * (0.28 * sh_w)          # Opens slightly outward right
        seq[:, 16, 1] += hold * (0.26 * sh_w)
        seq[:, 14, 0] -= hold * (0.22 * sh_w)
        seq[:, 12, 2] += hold * (0.10 * sh_w)

    elif code == "JUMP":
        # BOTH arms pulled sharply back together (+z) & slightly down/wide + upward torso pop!
        seq[:, [15, 16], 2] += (env * (0.42 + 0.32 * sh_w))[:, None]
        seq[:, [13, 14], 2] += (env * (0.34 + 0.26 * sh_w))[:, None]
        seq[:, 15, 0] += env * (0.34 * sh_w)
        seq[:, 16, 0] -= env * (0.34 * sh_w)
        seq[:, [15, 16], 1] += (env * (0.32 * sh_w))[:, None]
        seq[:, [0, 11, 12], 1] -= (env * (0.22 * sh_w))[:, None]  # Slight upward lift
        if mode == "full_body":
            seq[:, :, 1] -= (env * (0.55 * sh_w))[:, None]

    elif code == "PUNCH":
        # RIGHT fist (16) punches rapidly straight forward (-z toward camera)!
        seq[:, 16, 2] -= env * (0.52 + 0.40 * sh_w)
        seq[:, 16, 0] += env * (0.22 * sh_w)
        seq[:, 16, 1] += env * (0.30 * sh_w)           # Drops from upright guard into straight punch level
        seq[:, 14, 2] -= env * (0.26 + 0.18 * sh_w)
        seq[:, 14, 1] -= env * (0.14 * sh_w)
        seq[:, 12, 2] -= env * (0.16 * sh_w)
        seq[:, 11, 2] += env * (0.08 * sh_w)

    elif code == "KICK":
        if mode == "upper_body":
            # LEFT fist (15) punches straight forward (-z toward camera) -> triggers KICK!
            seq[:, 15, 2] -= env * (0.52 + 0.40 * sh_w)
            seq[:, 15, 0] -= env * (0.22 * sh_w)
            seq[:, 15, 1] += env * (0.30 * sh_w)
            seq[:, 13, 2] -= env * (0.26 + 0.18 * sh_w)
            seq[:, 13, 1] -= env * (0.14 * sh_w)
            seq[:, 11, 2] -= env * (0.16 * sh_w)
            seq[:, 12, 2] += env * (0.08 * sh_w)
        else:
            # Full-body backup: right leg high snap kick forward (-z) & up (-y)
            seq[:, 26, 1] -= env * (1.20 * sh_w)
            seq[:, 26, 2] -= env * 0.30
            seq[:, 28, 1] -= env * (2.10 * sh_w)
            seq[:, 28, 2] -= env * 0.52
            seq[:, [0, 11, 12], 2] += (env * 0.14)[:, None]

    elif code == "SPECIAL_BEAM":
        # ULTRAMAN SPACIUM BEAM (+) CROSS POSE:
        #   - Right forearm vertical upright near center-chest (R_elbow=14 low-center, R_wrist=16 high-center)
        #   - Left forearm horizontal across chest with L_wrist (15) touching R_elbow (14)!
        hold = _step_hold(t, rng.uniform(0.14, 0.42)) * amp if rng.random() < 0.55 else env
        w = np.clip(hold, 0.0, 1.0)[:, None]
        mid_sh = 0.5 * (base[11] + base[12])
        # Target Ultraman (+) joint coordinates
        r_el_tgt = mid_sh + np.array([-0.08 * sh_w, 0.38 * sh_w, -0.22], dtype=np.float32)
        r_wr_tgt = mid_sh + np.array([-0.06 * sh_w, -0.52 * sh_w, -0.26], dtype=np.float32)  # vertical UP!
        l_el_tgt = mid_sh + np.array([0.82 * sh_w, 0.36 * sh_w, -0.18], dtype=np.float32)    # wide horizontal!
        l_wr_tgt = r_el_tgt + np.array([0.04 * sh_w, -0.02 * sh_w, -0.05], dtype=np.float32) # touching R elbow!

        seq[:, 14] = (1.0 - w) * seq[:, 14] + w * r_el_tgt
        seq[:, 16] = (1.0 - w) * seq[:, 16] + w * r_wr_tgt
        seq[:, 13] = (1.0 - w) * seq[:, 13] + w * l_el_tgt
        seq[:, 15] = (1.0 - w) * seq[:, 15] + w * l_wr_tgt

    elif code == "BLOCK":
        # X-Cross Guard tightly in front of face/nose (Left wrist crosses to right side, Right wrist crosses to left side!)
        hold = _step_hold(t, rng.uniform(0.10, 0.35)) * amp
        w = np.clip(hold, 0.0, 1.0)[:, None]
        nose = base[0]
        l_wr_tgt = nose + np.array([-0.22 * sh_w, 0.10 * sh_w, -0.24], dtype=np.float32)
        r_wr_tgt = nose + np.array([0.22 * sh_w, 0.10 * sh_w, -0.24], dtype=np.float32)
        l_el_tgt = nose + np.array([0.32 * sh_w, 0.72 * sh_w, -0.18], dtype=np.float32)
        r_el_tgt = nose + np.array([-0.32 * sh_w, 0.72 * sh_w, -0.18], dtype=np.float32)
        seq[:, 15] = (1.0 - w) * seq[:, 15] + w * l_wr_tgt
        seq[:, 16] = (1.0 - w) * seq[:, 16] + w * r_wr_tgt
        seq[:, 13] = (1.0 - w) * seq[:, 13] + w * l_el_tgt
        seq[:, 14] = (1.0 - w) * seq[:, 14] + w * r_el_tgt

    elif code == "DUCK":
        # From upright parallel guard, BOTH arms extend STRAIGHT OUT forward/parallel (-z, elbows straight!)
        # Distinct from PUNCH (right arm only), KICK (left arm only), SPECIAL_BEAM (+ cross), BLOCK (X cross)!
        hold = _step_hold(t, rng.uniform(0.10, 0.34)) * amp if rng.random() < 0.75 else env
        w = np.clip(hold, 0.0, 1.0)[:, None]
        l_sh, r_sh = base[11], base[12]
        # Both arms reach straight out parallel at shoulder height toward camera (-z)
        l_el_tgt = l_sh + np.array([0.04 * sh_w, 0.06 * sh_w, -0.34], dtype=np.float32)
        r_el_tgt = r_sh + np.array([-0.04 * sh_w, 0.06 * sh_w, -0.34], dtype=np.float32)
        l_wr_tgt = l_sh + np.array([0.05 * sh_w, 0.04 * sh_w, -0.68], dtype=np.float32)
        r_wr_tgt = r_sh + np.array([-0.05 * sh_w, 0.04 * sh_w, -0.68], dtype=np.float32)
        seq[:, 13] = (1.0 - w) * seq[:, 13] + w * l_el_tgt
        seq[:, 14] = (1.0 - w) * seq[:, 14] + w * r_el_tgt
        seq[:, 15] = (1.0 - w) * seq[:, 15] + w * l_wr_tgt
        seq[:, 16] = (1.0 - w) * seq[:, 16] + w * r_wr_tgt
        # Slight torso dip optional in full_body
        if mode == "full_body":
            seq[:, [0, 11, 12], 1] += (hold * (0.28 * sh_w))[:, None]

    _sync_tips(seq)

    # Mild camera tilt augmentation
    theta = rng.uniform(-0.10, 0.10)
    c, s = np.cos(theta), np.sin(theta)
    rot = np.array([[c, -s], [s, c]], dtype=np.float32)
    seq[:, :, :2] = (seq[:, :, :2] - 0.5) @ rot.T + 0.5

    # MediaPipe landmark noise
    seq += rng.normal(0.0, rng.uniform(0.004, 0.015), size=seq.shape).astype(np.float32)
    return seq.astype(np.float32)


def load_real_recordings(mode: str) -> Tuple[List[np.ndarray], List[int]]:
    raw_dir = DATA_DIR / f"raw_{mode}"
    X_raw, y_raw = [], []
    if not raw_dir.exists():
        return X_raw, y_raw
    for idx, code in enumerate(ACTION_CODES):
        cls_dir = raw_dir / code
        if not cls_dir.exists():
            continue
        for fpath in sorted(cls_dir.glob("*.npz")):
            d = np.load(fpath)
            seq = d["landmarks"]
            if seq.shape[0] != SEQ_LEN:
                old_t = np.linspace(0, 1, seq.shape[0])
                new_t = np.linspace(0, 1, SEQ_LEN)
                resampled = np.zeros((SEQ_LEN, seq.shape[1], seq.shape[2]), dtype=np.float32)
                for j in range(seq.shape[1]):
                    for k in range(seq.shape[2]):
                        resampled[:, j, k] = np.interp(new_t, old_t, seq[:, j, k])
                seq = resampled
            X_raw.append(seq[:, :, :3].astype(np.float32))
            y_raw.append(idx)
    return X_raw, y_raw


def build_dataset(
    mode: str = "upper_body",
    samples_per_class: int = 260,
    seed: int = 42,
    save_cache: bool = True,
) -> Dict[str, np.ndarray]:
    rng = np.random.default_rng(seed)
    all_seqs: List[np.ndarray] = []
    all_labels: List[int] = []

    for cls_idx in range(NUM_CLASSES):
        n_cls = int(samples_per_class * (1.3 if cls_idx == 0 else 1.0))
        for _ in range(n_cls):
            all_seqs.append(generate_single_sequence(cls_idx, mode, rng))
            all_labels.append(cls_idx)

    real_seqs, real_labels = load_real_recordings(mode)
    real_count = len(real_seqs)
    if real_count > 0:
        for seq, lbl in zip(real_seqs, real_labels):
            all_seqs.append(seq)
            all_labels.append(lbl)
            for _ in range(2):
                all_seqs.append(seq + rng.normal(0.0, 0.006, size=seq.shape).astype(np.float32))
                all_labels.append(lbl)

    X = np.stack([extract_sequence_features(s, mode=mode) for s in all_seqs], axis=0)
    y = np.asarray(all_labels, dtype=np.int64)

    train_idx, val_idx, test_idx = [], [], []
    for cls_idx in range(NUM_CLASSES):
        idxs = np.where(y == cls_idx)[0]
        rng.shuffle(idxs)
        n = len(idxs)
        n_train = int(0.70 * n)
        n_val = int(0.15 * n)
        train_idx.extend(idxs[:n_train])
        val_idx.extend(idxs[n_train:n_train + n_val])
        test_idx.extend(idxs[n_train + n_val:])

    rng.shuffle(train_idx)
    rng.shuffle(val_idx)
    rng.shuffle(test_idx)

    X_train = X[train_idx]
    mean = X_train.mean(axis=(0, 1), keepdims=True).astype(np.float32)
    std = (X_train.std(axis=(0, 1), keepdims=True) + 1e-5).astype(np.float32)

    dataset = {
        "X_train": (X[train_idx] - mean) / std,
        "y_train": y[train_idx],
        "X_val": (X[val_idx] - mean) / std,
        "y_val": y[val_idx],
        "X_test": (X[test_idx] - mean) / std,
        "y_test": y[test_idx],
        "mean": mean.squeeze(0),
        "std": std.squeeze(0),
        "real_count": np.array([real_count], dtype=np.int64),
    }
    if save_cache:
        DATA_DIR.mkdir(parents=True, exist_ok=True)
        np.savez_compressed(DATA_DIR / f"dataset_{mode}.npz", **dataset)
    return dataset


def generate_idle_distractor_stream(
    mode: str = "upper_body",
    num_windows: int = 400,
    seed: int = 999,
) -> Tuple[np.ndarray, np.ndarray]:
    rng = np.random.default_rng(seed)
    feats, energies = [], []
    for _ in range(num_windows):
        seq = generate_single_sequence(0, mode, rng)
        if rng.random() < 0.35:
            drift = np.linspace(0, rng.uniform(-0.07, 0.07), SEQ_LEN, dtype=np.float32)
            seq[:, :, 0] += drift[:, None]
        feats.append(extract_sequence_features(seq, mode=mode))
        energies.append(compute_motion_energy(seq, mode=mode))
    return np.stack(feats, axis=0), np.asarray(energies, dtype=np.float32)
