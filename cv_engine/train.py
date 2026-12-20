"""Train Temporal Action Recognition models (BiLSTM-Attn, TCN, Transformer).

Supports both:
  - upper_body (primary laptop mode)
  - full_body  (backup standing mode)

Usage:
  python train.py --mode upper_body --arch all --epochs 35
  python train.py --mode all --arch all --epochs 35
"""

import argparse
import json
import time
from pathlib import Path
from typing import Dict

import numpy as np
import torch
import torch.nn as nn
from torch.utils.data import DataLoader, TensorDataset

from config import ARCHITECTURES, CHECKPOINT_DIR, DATA_DIR, MODES, NUM_CLASSES, SEQ_LEN
from models import build_model, count_parameters
from synthetic_data import build_dataset


def train_single(
    mode: str,
    arch: str,
    dataset: Dict[str, np.ndarray],
    epochs: int = 32,
    batch_size: int = 64,
    lr: float = 1.5e-3,
    seed: int = 42,
) -> Dict:
    torch.manual_seed(seed)
    np.random.seed(seed)
    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")

    X_train = torch.tensor(dataset["X_train"], dtype=torch.float32)
    y_train = torch.tensor(dataset["y_train"], dtype=torch.long)
    X_val = torch.tensor(dataset["X_val"], dtype=torch.float32)
    y_val = torch.tensor(dataset["y_val"], dtype=torch.long)

    input_dim = X_train.shape[-1]
    model = build_model(arch, input_dim, NUM_CLASSES).to(device)
    n_params = count_parameters(model)

    train_loader = DataLoader(TensorDataset(X_train, y_train), batch_size=batch_size, shuffle=True)
    val_loader = DataLoader(TensorDataset(X_val, y_val), batch_size=batch_size, shuffle=False)

    criterion = nn.CrossEntropyLoss(label_smoothing=0.05)
    optimizer = torch.optim.AdamW(model.parameters(), lr=lr, weight_decay=1e-3)
    scheduler = torch.optim.lr_scheduler.CosineAnnealingLR(optimizer, T_max=epochs)

    best_val_acc = -1.0
    best_state = None
    history = {"train_loss": [], "val_acc": []}

    t0 = time.perf_counter()
    for ep in range(1, epochs + 1):
        model.train()
        total_loss = 0.0
        for bx, by in train_loader:
            bx, by = bx.to(device), by.to(device)
            # Mild feature-space Gaussian jitter regularization
            bx = bx + 0.03 * torch.randn_like(bx)
            optimizer.zero_grad()
            logits = model(bx)
            loss = criterion(logits, by)
            loss.backward()
            torch.nn.utils.clip_grad_norm_(model.parameters(), 2.0)
            optimizer.step()
            total_loss += float(loss.item()) * bx.size(0)
        scheduler.step()

        avg_loss = total_loss / len(X_train)

        model.eval()
        correct = 0
        with torch.no_grad():
            for bx, by in val_loader:
                bx, by = bx.to(device), by.to(device)
                preds = model(bx).argmax(dim=-1)
                correct += int((preds == by).sum().item())
        val_acc = correct / len(X_val)

        history["train_loss"].append(round(avg_loss, 4))
        history["val_acc"].append(round(val_acc, 4))

        if val_acc >= best_val_acc:
            best_val_acc = val_acc
            best_state = {k: v.cpu().clone() for k, v in model.state_dict().items()}

        if ep == 1 or ep % 8 == 0 or ep == epochs:
            print(f"  [{mode} | {arch}] Epoch {ep:02d}/{epochs} | loss={avg_loss:.4f} | val_acc={val_acc*100:.2f}%")

    train_sec = time.perf_counter() - t0

    CHECKPOINT_DIR.mkdir(parents=True, exist_ok=True)
    ckpt_path = CHECKPOINT_DIR / f"{mode}_{arch}.pt"
    torch.save(
        {
            "arch": arch,
            "mode": mode,
            "seq_len": SEQ_LEN,
            "input_dim": input_dim,
            "num_classes": NUM_CLASSES,
            "model_state": best_state,
            "mean": dataset["mean"],
            "std": dataset["std"],
            "best_val_acc": best_val_acc,
            "num_params": n_params,
            "train_sec": round(train_sec, 2),
        },
        ckpt_path,
    )
    print(f"  -> Saved {ckpt_path.name} (best val_acc={best_val_acc*100:.2f}%, params={n_params:,}, time={train_sec:.1f}s)")
    return {
        "mode": mode,
        "arch": arch,
        "best_val_acc": best_val_acc,
        "num_params": n_params,
        "train_sec": round(train_sec, 2),
        "checkpoint": str(ckpt_path),
        "history": history,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Train Temporal Action Recognition models.")
    parser.add_argument("--mode", choices=[*MODES, "all"], default="all")
    parser.add_argument("--arch", choices=[*ARCHITECTURES, "all"], default="all")
    parser.add_argument("--samples-per-class", type=int, default=260)
    parser.add_argument("--epochs", type=int, default=30)
    parser.add_argument("--batch-size", type=int, default=64)
    parser.add_argument("--rebuild-data", action="store_true")
    args = parser.parse_args()

    target_modes = list(MODES) if args.mode == "all" else [args.mode]
    target_archs = list(ARCHITECTURES) if args.arch == "all" else [args.arch]

    summary = []
    for mode in target_modes:
        cache_path = DATA_DIR / f"dataset_{mode}.npz"
        if cache_path.exists() and not args.rebuild_data:
            print(f"\n=== Loading cached dataset for mode='{mode}' ({cache_path.name}) ===")
            loaded = np.load(cache_path)
            dataset = {k: loaded[k] for k in loaded.files}
        else:
            print(f"\n=== Building dataset for mode='{mode}' ({args.samples_per_class} samples/class + real recordings) ===")
            dataset = build_dataset(mode=mode, samples_per_class=args.samples_per_class, save_cache=True)

        print(
            f"Dataset [{mode}]: train={len(dataset['y_train'])}, val={len(dataset['y_val'])}, "
            f"test={len(dataset['y_test'])}, real_samples={int(dataset['real_count'][0])}, "
            f"feature_dim={dataset['X_train'].shape[-1]}"
        )
        for arch in target_archs:
            res = train_single(mode, arch, dataset, epochs=args.epochs, batch_size=args.batch_size)
            summary.append(res)

    CHECKPOINT_DIR.mkdir(parents=True, exist_ok=True)
    with open(CHECKPOINT_DIR / "train_summary.json", "w", encoding="utf-8") as f:
        json.dump(summary, f, indent=2, ensure_ascii=False)
    print("\nTraining complete! Run `python evaluate.py --mode all` for full metrics & plots.")


if __name__ == "__main__":
    main()
