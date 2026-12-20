"""Temporal Action Recognition architectures for Topic 12:
1. BiLSTMAttention — Bidirectional LSTM + Additive Temporal Attention
2. TemporalConvNet (TCN) — Multi-scale Dilated 1D Residual Convolutions
3. TemporalTransformer — Lightweight Transformer Encoder with Sinusoidal PE
"""

import math
import torch
import torch.nn as nn
import torch.nn.functional as F


class TemporalAttentionPool(nn.Module):
    """Learns per-timestep importance weights so the model focuses on peak strike frames."""

    def __init__(self, hidden_dim: int):
        super().__init__()
        self.attn = nn.Sequential(
            nn.Linear(hidden_dim, hidden_dim // 2),
            nn.Tanh(),
            nn.Linear(hidden_dim // 2, 1),
        )

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        # x: (B, T, D)
        scores = self.attn(x).squeeze(-1)          # (B, T)
        weights = F.softmax(scores, dim=-1)        # (B, T)
        context = torch.bmm(weights.unsqueeze(1), x).squeeze(1)  # (B, D)
        return context


class BiLSTMAttention(nn.Module):
    def __init__(self, input_dim: int, num_classes: int, hidden_dim: int = 128, dropout: float = 0.25):
        super().__init__()
        self.input_proj = nn.Sequential(
            nn.Linear(input_dim, hidden_dim),
            nn.LayerNorm(hidden_dim),
            nn.GELU(),
            nn.Dropout(dropout * 0.5),
        )
        self.lstm = nn.LSTM(
            input_size=hidden_dim,
            hidden_size=hidden_dim,
            num_layers=2,
            batch_first=True,
            bidirectional=True,
            dropout=dropout,
        )
        self.pool = TemporalAttentionPool(hidden_dim * 2)
        self.head = nn.Sequential(
            nn.LayerNorm(hidden_dim * 4),
            nn.Dropout(dropout),
            nn.Linear(hidden_dim * 4, hidden_dim),
            nn.GELU(),
            nn.Linear(hidden_dim, num_classes),
        )

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        # x: (B, T, F)
        h = self.input_proj(x)
        out, _ = self.lstm(h)             # (B, T, 2H)
        attn_feat = self.pool(out)        # (B, 2H)
        max_feat = out.max(dim=1).values  # (B, 2H)
        feat = torch.cat([attn_feat, max_feat], dim=-1)
        return self.head(feat)


class TCNBlock(nn.Module):
    def __init__(self, in_ch: int, out_ch: int, kernel_size: int = 3, dilation: int = 1, dropout: float = 0.2):
        super().__init__()
        pad = (kernel_size - 1) * dilation // 2
        self.conv1 = nn.Conv1d(in_ch, out_ch, kernel_size, padding=pad, dilation=dilation)
        self.bn1 = nn.BatchNorm1d(out_ch)
        self.conv2 = nn.Conv1d(out_ch, out_ch, kernel_size, padding=pad, dilation=dilation)
        self.bn2 = nn.BatchNorm1d(out_ch)
        self.drop = nn.Dropout(dropout)
        self.shortcut = nn.Conv1d(in_ch, out_ch, 1) if in_ch != out_ch else nn.Identity()

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        # x: (B, C, T)
        h = F.gelu(self.bn1(self.conv1(x)))
        h = self.drop(h)
        h = F.gelu(self.bn2(self.conv2(h)))
        h = self.drop(h)
        return F.gelu(h + self.shortcut(x))


class TemporalConvNet(nn.Module):
    def __init__(self, input_dim: int, num_classes: int, channels: int = 128, dropout: float = 0.2):
        super().__init__()
        self.stem = nn.Sequential(
            nn.Conv1d(input_dim, channels, kernel_size=1),
            nn.BatchNorm1d(channels),
            nn.GELU(),
        )
        self.blocks = nn.Sequential(
            TCNBlock(channels, channels, kernel_size=3, dilation=1, dropout=dropout),
            TCNBlock(channels, channels, kernel_size=3, dilation=2, dropout=dropout),
            TCNBlock(channels, channels * 2, kernel_size=3, dilation=4, dropout=dropout),
        )
        self.head = nn.Sequential(
            nn.LayerNorm(channels * 4),
            nn.Dropout(dropout),
            nn.Linear(channels * 4, channels),
            nn.GELU(),
            nn.Linear(channels, num_classes),
        )

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        # x: (B, T, F) -> (B, F, T)
        h = x.transpose(1, 2)
        h = self.stem(h)
        h = self.blocks(h)
        avg_p = h.mean(dim=-1)
        max_p = h.max(dim=-1).values
        return self.head(torch.cat([avg_p, max_p], dim=-1))


class SinusoidalPE(nn.Module):
    def __init__(self, d_model: int, max_len: int = 128):
        super().__init__()
        pe = torch.zeros(max_len, d_model)
        pos = torch.arange(0, max_len, dtype=torch.float32).unsqueeze(1)
        div = torch.exp(torch.arange(0, d_model, 2).float() * (-math.log(10000.0) / d_model))
        pe[:, 0::2] = torch.sin(pos * div)
        pe[:, 1::2] = torch.cos(pos * div)
        self.register_buffer("pe", pe.unsqueeze(0))

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        return x + self.pe[:, : x.size(1)]


class TemporalTransformer(nn.Module):
    def __init__(self, input_dim: int, num_classes: int, d_model: int = 128, nhead: int = 4, dropout: float = 0.2):
        super().__init__()
        self.embed = nn.Sequential(
            nn.Linear(input_dim, d_model),
            nn.LayerNorm(d_model),
            nn.GELU(),
        )
        self.pe = SinusoidalPE(d_model)
        enc_layer = nn.TransformerEncoderLayer(
            d_model=d_model,
            nhead=nhead,
            dim_feedforward=d_model * 2,
            dropout=dropout,
            activation="gelu",
            batch_first=True,
            norm_first=True,
        )
        self.encoder = nn.TransformerEncoder(enc_layer, num_layers=2, enable_nested_tensor=False)
        self.pool = TemporalAttentionPool(d_model)
        self.head = nn.Sequential(
            nn.LayerNorm(d_model * 2),
            nn.Dropout(dropout),
            nn.Linear(d_model * 2, d_model),
            nn.GELU(),
            nn.Linear(d_model, num_classes),
        )

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        h = self.pe(self.embed(x))
        h = self.encoder(h)
        attn_feat = self.pool(h)
        mean_feat = h.mean(dim=1)
        return self.head(torch.cat([attn_feat, mean_feat], dim=-1))


def build_model(arch: str, input_dim: int, num_classes: int) -> nn.Module:
    if arch == "bilstm_attn":
        return BiLSTMAttention(input_dim, num_classes)
    if arch == "tcn":
        return TemporalConvNet(input_dim, num_classes)
    if arch == "transformer":
        return TemporalTransformer(input_dim, num_classes)
    raise ValueError(f"Unknown architecture: {arch}")


def count_parameters(model: nn.Module) -> int:
    return sum(p.numel() for p in model.parameters() if p.requires_grad)
