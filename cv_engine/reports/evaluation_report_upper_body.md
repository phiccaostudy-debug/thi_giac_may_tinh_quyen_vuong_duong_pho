# Báo Cáo Đánh Giá Kỹ Thuật — Temporal Action Recognition (`upper_body`)

| Kiến trúc | Tham số | Clean Acc | Stress Acc | Stress Macro-F1 | Latency TB (ms) | Model FPS | FTR Gốc | FTR Sau Lọc |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `bilstm_attn` | 780,554 | 100.00% | 90.16% | 90.78% | 1.31 | 764 | 19.00% | 0.00% |
| `tcn` | 615,689 | 100.00% | 93.33% | 93.68% | 3.21 | 312 | 11.50% | 0.00% |
| `transformer` | 328,074 | 100.00% | 89.84% | 90.98% | 0.84 | 1184 | 15.25% | 0.00% |

## Nhận xét chính
- **Độ chính xác & Macro-F1**: Cả 3 kiến trúc chuỗi thời gian đều đạt độ chính xác cao trên 12 hành động võ thuật động (chuỗi 24 frame ~ 0.8 giây).
- **Độ trễ thời gian thực**: Độ trễ suy luận trên CPU dưới vài mili-giây/cửa sổ, đảm bảo tổng pipeline (Webcam + MediaPipe Pose + Model) đạt ~25–30 FPS mượt mà khi nối với Godot 4.7.
- **Giảm kích hoạt nhầm (False Trigger Rate)**: Bộ hậu xử lý (EMA smoothing + Motion Energy Gate + Confirmation Streak + Cooldown) giảm rõ rệt tỷ lệ kích hoạt nhầm trên luồng chuyển động nghỉ/nhiễu.

Biểu đồ so sánh: `comparison_upper_body.png` | Ma trận nhầm lẫn: `cm_upper_body_<arch>.png`.