# BÁO CÁO KỸ THUẬT: THỊ GIÁC MÁY TÍNH & KIẾN TRÚC GAME 3D
**Đề tài (Chủ đề 12):** Quyền Vương Đường Phố — Temporal Action Recognition  
**Công nghệ:** Python 3.14 • MediaPipe PoseLandmarker 1.3.0 • PyTorch 2.15 • OpenCV 5.1 • Godot 4.7 (GDScript 2.0)

---

## 1. Kiến Trúc Hệ Thống Tổng Thể

Hệ thống được thiết kế theo mô hình **tách biệt tiến trình thời gian thực (Decoupled Real-time Architecture)** gồm hai module độc lập giao tiếp qua giao thức **UDP nội bộ (`127.0.0.1:5055`)**, đảm bảo tốc độ xử lý hình ảnh của Python không làm nghẽn vòng lặp dựng hình 60 FPS của Godot 4.7 và giảm thiểu độ trễ đầu-cuối (end-to-end latency):

```mermaid
flowchart LR
    CAM["Webcam (640x480 @ 30 FPS)"] --> MP["MediaPipe PoseLandmarker Lite<br/>(33 Khớp 3D trên ảnh gốc)"]
    MP --> WIN["Cửa sổ trượt T = 24 frame (~0.8s)"]
    WIN --> FEAT["Trích xuất đặc trưng cơ thể<br/>Upper-Body: 155d | Full-Body: 243d"]
    FEAT --> DL["Mô hình Temporal Deep Learning<br/>(BiLSTM-Attn / TCN / Transformer)"]
    DL --> PP["Bộ hậu xử lý chống kích hoạt nhầm<br/>(EMA + Energy Gate + Streak + Cooldown)"]
    PP -->|"UDP JSON (127.0.0.1:5055)"| RECV["Godot CVReceiver.gd"]
    KB["Bàn phím P1 / P2"] --> CTRL["PlayerController.gd"]
    RECV --> CTRL
    CTRL --> COMBAT["2.5D/3D Street Fighter Combat<br/>(Fighter + EnemyAI + 65-Bone Animator)"]
    COMBAT --> LOG["TelemetryLogger.gd<br/>(playtest_comparison.csv)"]
```

---

## 2. Module Thị Giác Máy Tính (`cv_engine/`)

### 2.1. Trích Xuất Khung Xương & Xử Lý Đảo Trái/Phải
- Sử dụng **MediaPipe Tasks API (`PoseLandmarker`, mô hình `pose_landmarker_lite.task`, ~5.78 MB)** được cache sẵn offline tại `cv_engine/pose_models/` ([pose_extractor.py](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/cv_engine/pose_extractor.py)).
- **Kỹ thuật chống ngược Trái/Phải**: Khung hình gốc **không lật** được đưa vào MediaPipe để giữ đúng giải phẫu khớp (vai/tay trái = khớp `11, 13, 15`; vai/tay phải = khớp `12, 14, 16`), sau đó chỉ lật ngang (`1.0 - x`) ở bước vẽ HUD gương trên cửa sổ OpenCV cho người chơi dễ quan sát.

### 2.2. Kỹ Nghệ Đặc Trưng Không Gian – Thời Gian Hai Chế Độ ([features.py](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/cv_engine/features.py))
Hệ thống hỗ trợ song song **2 chế độ nhận dạng** (chuyển nóng trực tiếp bằng phím `M`):
- **Chế độ Nửa Thân (`upper_body` — Mặc định cho laptop)**: Chọn $N = 13$ khớp thân trên (`0, 11–20, 23, 24`). Chuẩn hóa tâm theo trung điểm hai vai và tỉ lệ theo độ rộng vai $w_{\text{shoulder}}$ để bất biến với khoảng cách ngồi và vóc dáng người chơi.
- **Chế độ Toàn Thân (`full_body` — Dự phòng đứng xa 2–2.5m)**: Chọn $N = 21$ khớp toàn thân (thêm khớp gối, cổ chân, gót, mũi chân `25–32`). Chuẩn hóa tâm theo trung điểm hai hông và chiều cao thân mình.

Trên mỗi cửa sổ trượt $T = 24$ frame, vector đặc trưng tại thời điểm $t$ kết hợp:
1. **Tọa độ chuẩn hóa**: $P_t \in \mathbb{R}^{3N}$.
2. **Vận tốc khung xương bậc 1**: $V_t = P_t - P_{t-1}$ (phân biệt rõ đẩy tay về trước vs kéo tay về sau).
3. **Gia tốc khung xương bậc 2**: $A_t = V_t - V_{t-1}$ (bắt đỉnh xung lực đấm/nhảy).
4. **Đặc trưng cơ sinh học $B_t$ và đạo hàm $\Delta B_t$**: Cosin góc khuỷu tay trái/phải, góc vai, vector cổ tay tương đối theo vai, khoảng cách hai cổ tay (phân biệt `BLOCK` chữ X vs `SPECIAL_BEAM` chữ thập `+` vs `DUCK` hai tay duỗi thẳng), độ nghiêng thân, và thêm góc gối/độ nâng bàn chân ở chế độ `full_body`.

Tổng kích thước đầu vào:
- `upper_body`: $(24 \times 155)$
- `full_body`: $(24 \times 243)$

### 2.3. So Sánh 3 Kiến Trúc Học Sâu Chuỗi Thời Gian ([models.py](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/cv_engine/models.py))
Cả 3 mô hình đều được huấn luyện bằng PyTorch (`AdamW`, `CosineAnnealingLR`, `CrossEntropyLoss(label_smoothing=0.05)`, nhiễu Gaussian không gian đặc trưng $\sigma = 0.03$, chuẩn hóa Z-score theo tập train):
1. **BiLSTM + Temporal Attention (`bilstm_attn`)**: Chiếu tuyến tính + LayerNorm → BiLSTM 2 tầng (`hidden=128`, 2 chiều `256d`) → Gộp **Additive Temporal Attention Pooling** (tự động dồn trọng số vào các frame đỉnh đòn) và Max Pooling.
2. **Temporal Convolutional Network (`tcn`)**: 3 khối Residual Dilated Conv1D với độ giãn nở $d \in \{1, 2, 4\}$, BatchNorm1D, GELU, Dropout → Global Avg + Max Pooling. Bắt mẫu cục bộ – toàn cục rất bền vững trước nhiễu khớp.
3. **Temporal Transformer (`transformer`)**: Linear Embedding + Sinusoidal Positional Encoding → 2 tầng Transformer Encoder (`d_model=128, nhead=4, norm_first=True`) → Attention + Mean Pooling. Nhẹ nhất về tham số và đạt độ trễ suy luận thấp nhất (~1 ms).

### 2.4. Bộ Hậu Xử Lý Chống Kích Hoạt Nhầm ([postprocess.py](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/cv_engine/postprocess.py))
Để xử lý luồng video liên tục và tránh lỗi 1 cú đấm bị gửi thành 2–3 lệnh hoặc nhiễu đứng yên kích hoạt nhầm:
1. **Lọc trung bình trượt hàm mũ (EMA)**: $\tilde{p}_t = \alpha p_t + (1 - \alpha)\tilde{p}_{t-1}$ ($\alpha = 0.55$).
2. **Cổng năng lượng chuyển động (Motion Energy Gate)**: Tính độ dịch chuyển trung bình trên nửa sau cửa sổ trượt; các đòn xung (`PUNCH`, `KICK`, `JUMP`, `SPECIAL_BEAM`) bị chặn nếu năng lượng chuyển động nhỏ hơn ngưỡng $E_{\min}$.
3. **Xác nhận chuỗi liên tiếp & Trễ trễ hồi (Hysteresis)**: Cần $K = 2$ cửa sổ liên tiếp vượt ngưỡng tin cậy $\tau = 0.72$ (với hành động duy trì như `MOVE_FORWARD`, `MOVE_BACK`, `BLOCK`, `DUCK`, ngưỡng duy trì giảm còn $\tau - 0.10$ tránh nhấp nháy).
4. **Thời gian hồi chiêu theo hành động (Refractory Cooldown)**: Ngăn lặp lệnh trong khoảng `0.32s – 0.80s` sau mỗi đòn xung.

---

## 3. Kết Quả Đánh Giá Kỹ Thuật Thực Nghiệm

Đánh giá được thực hiện bởi [evaluate.py](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/cv_engine/evaluate.py) trên 2 kịch bản:
- **Tập Test chuẩn (`Clean Acc`)**: 336 chuỗi kiểm thử phân tầng theo lớp.
- **Tập Stress-Test mô phỏng điều kiện webcam khắc nghiệt**: Nhiễu tọa độ mạnh $\sigma \in [0.022, 0.048]$, lệch pha thời gian ngẫu nhiên $\pm 6$ frame, và đóng băng che khuất ngẫu nhiên 3–8 khớp trong 3–6 frame (315 chuỗi).
- **Ablation Tỷ lệ kích hoạt nhầm (FTR)**: 400 cửa sổ nhiễu nghỉ/nhúc nhích/động tác dở dang, so sánh **Softmax gốc** vs **Có bộ hậu xử lý**.

### 3.1. Chế độ Nửa Thân (`upper_body` — Mặc định)

| Kiến trúc | Tham số | Clean Acc | Stress Acc | Stress Macro-F1 | Latency TB (CPU) | P95 Latency | Model FPS | FTR Gốc | FTR Sau Lọc |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `bilstm_attn` | 780,554 | 100.00% | 90.16% | 90.78% | 1.44 ms | 2.09 ms | 693 | 19.00% | **0.00%** |
| **`tcn`** | 615,689 | 100.00% | **93.33%** | **93.68%** | 4.38 ms | 5.20 ms | 228 | 11.50% | **0.00%** |
| **`transformer`** | **328,074** | 100.00% | 89.84% | 90.98% | **1.01 ms** | **1.26 ms** | **989** | 15.25% | **0.00%** |

*F1 từng lớp của mô hình tốt nhất (`upper_body / tcn`):* `IDLE: 0.862`, `MOVE_FORWARD: 0.796`, `MOVE_BACK: 0.971`, `JUMP: 1.000`, `PUNCH: 0.906`, `KICK: 0.971`, `SPECIAL_BEAM: 0.955`, `BLOCK: 0.986`, `DUCK: 0.986`.

### 3.2. Chế độ Toàn Thân (`full_body` — Dự phòng)

| Kiến trúc | Tham số | Clean Acc | Stress Acc | Stress Macro-F1 | Latency TB (CPU) | P95 Latency | Model FPS | FTR Gốc | FTR Sau Lọc |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `bilstm_attn` | 791,818 | 100.00% | 87.94% | 88.83% | 1.73 ms | 2.12 ms | 580 | 21.00% | **0.00%** |
| **`tcn`** | 626,953 | 100.00% | **97.78%** | **97.74%** | 3.77 ms | 4.71 ms | 265 | 14.00% | **0.00%** |
| **`transformer`** | **339,338** | 100.00% | 86.03% | 87.72% | **0.93 ms** | **1.10 ms** | **1,075** | 20.00% | **0.00%** |

*F1 từng lớp của `full_body / tcn`:* `IDLE: 0.906`, `MOVE_FORWARD: 0.986`, `MOVE_BACK: 0.986`, `JUMP: 0.933`, `PUNCH: 1.000`, `KICK: 1.000`, `SPECIAL_BEAM: 0.986`, `BLOCK: 1.000`, `DUCK: 1.000`.

### 3.3. Phân Tích Kỹ Thuật
- **TCN** đạt độ bền vững cao nhất trước nhiễu/che khuất/lệch pha ở cả 2 chế độ (`93.68%` nửa thân và `97.74%` toàn thân) nhờ trường tiếp nhận đa tỉ lệ của tích chập giãn nở 1D.
- **Temporal Transformer** nhẹ nhất (~328K–339K tham số) và nhanh nhất (`~1.0 ms/cửa sổ` trên CPU), phù hợp máy yếu.
- **BiLSTM-Attention** cân bằng tốt giữa độ chính xác (`90.78%` nửa thân) và tốc độ (`1.44 ms`).
- **Hiệu quả bộ hậu xử lý**: Giảm tỷ lệ kích hoạt nhầm trên luồng chuyển động nhiễu từ **11.50% – 21.00%** xuống **0.00%** trên cả 6 mô hình.
- Biểu đồ so sánh và 6 ma trận nhầm lẫn được lưu tại thư mục [cv_engine/reports/](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/cv_engine/reports/comparison_upper_body.png).

---

## 4. Kiến Trúc Kỹ Thuật Game 3D Godot 4.7 (`godot_game/`)

- **Autoload Singletons**:
  - [GameState.gd](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/godot_game/scripts/GameState.gd): Quản lý 4 chương/4 Boss, chỉ số nâng cấp 6 nhánh, lưu/tải JSON (`user://quyen_vuong_save.json`).
  - [CVReceiver.gd](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/godot_game/scripts/CVReceiver.gd): `PacketPeerUDP` lắng nghe non-blocking tại `127.0.0.1:5055`, tự phát hiện trạng thái kết nối và phát signal `action_received`.
  - [TelemetryLogger.gd](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/godot_game/scripts/TelemetryLogger.gd): Tự động ghi log so sánh chế độ chơi (CV vs Bàn phím) ra `user://playtest_comparison.csv`.
- **Hoạt ảnh 65 xương thủ tục & Trang phục gắn xương**:
  - [FighterAnimator.gd](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/godot_game/scripts/FighterAnimator.gd): Nội suy quaternion (`slerp`) trên 65 xương `Skeleton3D` của bộ asset `.glb` (`Elf_Male`, `Elf_Female`, `Orc_Male`, `Orc_Female`) cho 19 trạng thái chiến đấu (bao gồm dáng chữ thập `+` Ultraman, `WINDUP_LOW`, `WINDUP_HIGH`, `WINDUP_BOMB`, `WHIP_LOW/HIGH`, `AIR_KICK`).
  - [OutfitBuilder.gd](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/godot_game/scripts/OutfitBuilder.gd): Gắn trang phục võ thuật 3D bằng `BoneAttachment3D` khớp hoàn toàn với chuyển động xương.
- **Vật lý chiến đấu & AI đối thủ**:
  - [Fighter.gd](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/godot_game/scripts/Fighter.gd): Quản lý HP, Stress, Thể Lực, Debuff di chuyển, tường dọc chống nhảy qua đầu, Hit-Stop (`Engine.time_scale`), `Label3D` placeholder 1–4 nhịp trên đầu Boss.
  - [EnemyAI.gd](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/godot_game/scripts/EnemyAI.gd): Máy trạng thái hữu hạn 9 trạng thái (`FOOTSIES`, `APPROACH`, `RETREAT`, `BLOCKING`, `WINDUP`, `FEINT_PAUSE`, `RECOVER`, `ULTI_CHARGE`, `ULTI_BEAT`) điều khiển 4 Boss đặc trưng.
  - [Projectile.gd](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/godot_game/scripts/Projectile.gd) & [HazardBomb.gd](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/godot_game/scripts/HazardBomb.gd): Tia Điện Quang 3D đấu chưởng/xuyên thủ và Bom sàn đấu có vòng cảnh báo đếm ngược.
- **Giao tiếp gói tin UDP JSON chuẩn**:
```json
{
  "action": "SPECIAL_BEAM",
  "action_idx": 6,
  "vi_name": "Chiêu Điện Quang (+)",
  "confidence": 0.964,
  "sustained": false,
  "triggered": true,
  "mode": "upper_body",
  "arch": "tcn",
  "fps": 29.8,
  "latency_ms": 18.4
}
```
