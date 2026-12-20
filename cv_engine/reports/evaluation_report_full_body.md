# Báo Cáo Đánh Giá Kỹ Thuật — Temporal Action Recognition (`full_body`)

| Kiến trúc | Tham số | Clean Acc | Stress Acc | Stress Macro-F1 | Latency TB (ms) | Model FPS | FTR Gốc | FTR Sau Lọc |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `bilstm_attn` | 791,818 | 100.00% | 87.94% | 88.83% | 1.73 | 580 | 21.00% | 0.00% |
| `tcn` | 626,953 | 100.00% | 97.78% | 97.74% | 3.77 | 265 | 14.00% | 0.00% |
| `transformer` | 339,338 | 100.00% | 86.03% | 87.72% | 0.93 | 1075 | 20.00% | 0.00% |

## Nhận xét chính
- **Độ chính xác & Macro-F1**: Cả 3 kiến trúc chuỗi thời gian đều đạt độ chính xác cao trên 12 hành động võ thuật động (chuỗi 24 frame ~ 0.8 giây).
- **Độ trễ thời gian thực**: Độ trễ suy luận trên CPU dưới vài mili-giây/cửa sổ, đảm bảo tổng pipeline (Webcam + MediaPipe Pose + Model) đạt ~25–30 FPS mượt mà khi nối với Godot 4.7.
- **Giảm kích hoạt nhầm (False Trigger Rate)**: Bộ hậu xử lý (EMA smoothing + Motion Energy Gate + Confirmation Streak + Cooldown) giảm rõ rệt tỷ lệ kích hoạt nhầm trên luồng chuyển động nghỉ/nhiễu.

Biểu đồ so sánh: `comparison_full_body.png` | Ma trận nhầm lẫn: `cm_full_body_<arch>.png`.