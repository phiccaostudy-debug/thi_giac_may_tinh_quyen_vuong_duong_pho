# BÁO CÁO TỔNG HỢP ĐỒ ÁN MÔN THỊ GIÁC MÁY TÍNH
## CHỦ ĐỀ 12: QUYỀN VƯƠNG ĐƯỜNG PHỐ — GAME ĐỐI KHÁNG 3D ỨNG DỤNG TEMPORAL ACTION RECOGNITION

---

## 1. Đặt Vấn Đề & Mục Tiêu Đề Tài

Trong các trò chơi hành động truyền thống, người chơi tương tác chủ yếu qua bàn phím hoặc tay cầm. Đề tài **Quyền Vương Đường Phố (Chủ đề 12)** hướng tới xây dựng một **trò chơi võ thuật đối kháng 3D hoàn chỉnh** điều khiển trực tiếp bằng **chuyển động cơ thể qua webcam thông thường**, ứng dụng kỹ thuật **Nhận dạng hành động theo chuỗi thời gian (Temporal Action Recognition)**.

**Mục tiêu cân bằng cả hai hướng Khoa học máy tính & Công nghệ thông tin:**
1. **Về Thị giác máy tính (KHMT)**: Xây dựng pipeline nhận dạng **9 hành động động** theo cửa sổ chuỗi thời gian 24 frame, so sánh 3 kiến trúc học sâu (`BiLSTM-Attention`, `TCN`, `Temporal Transformer`) trên cả hai chế độ **Nửa thân (tối ưu ngồi trước laptop)** và **Toàn thân (dự phòng)**, tích hợp bộ lọc giảm kích hoạt nhầm và đo đạc đầy đủ Accuracy, Macro-F1, FPS, độ trễ và False Trigger Rate.
2. **Về Kỹ thuật phần mềm & Game 3D (CNTT)**: Xây dựng game đối kháng 2.5D/3D trên **Godot 4.7** với 4 chương cốt truyện, 4 Boss có cơ chế riêng, AI hành vi theo nhịp – tầm đánh, hoạt ảnh 65 xương thủ tục, Võ đường nâng cấp 6 nhánh và hạ tầng ghi log so sánh trải nghiệm CV vs Bàn phím.

---

## 2. Đối Chiếu Mức Độ Đáp Ứng Yêu Cầu Đề Bài (Sheet 2)

| STT | Hạng mục yêu cầu | Giải pháp triển khai trong đồ án | Đánh giá |
|---:|---|---|---|
| 1 | **Cốt truyện (3–5 chương)** | 4 chương liên kết giải cứu thành phố trên 4 bối cảnh 3D riêng biệt (Phố đêm, Ngã tư, Trạm y tế ngầm, Đại lộ hoàng hôn) | Đạt đầy đủ |
| 2 | **Gameplay (chiến đấu, combo, kỹ năng, nâng cấp)** | Chiến đấu theo tầm đánh & nhịp, Auto-combo Đấm 3 đòn / Đá 2 đòn / Đá bay, Tia Điện Quang toàn map, Thanh Thể Lực & Stress, Võ đường nâng cấp 6 nhánh + 2 kỹ năng mở khóa có lưu tự động | Đạt vượt chuẩn |
| 3 | **Đối thủ & Boss cuối màn** | 4 Boss đặc trưng: *Ám Ảnh Đỏ* (Roi dài thấp/cao), *Bác Sĩ Cuồng Nộ* (3 quả Bom luân phiên), *Huyết Độc Sư* (Debuff đi mất thể lực), *Đại Ca Bóng Tối* (Trùm cuối Phase 2 + Ulti 5 nhịp) | Đạt vượt chuẩn |
| 4 | **AI NPC / đối thủ** | FSM 9 trạng thái: giữ khoảng cách, nhịp bước, đòn giả (Feint), nhịp chuẩn bị 1–4 nhịp tỷ lệ tầm đánh + Placeholder 3D trên đầu Boss, Ulti 5 nhịp | Đạt đầy đủ |
| 5 | **Nhận dạng 8–15 hành động** | 9 hành động động trực quan (`IDLE`, `MOVE_FORWARD`, `MOVE_BACK`, `JUMP`, `PUNCH`, `KICK`, `SPECIAL_BEAM`, `BLOCK`, `DUCK`) cho cả 2 chế độ Nửa thân & Toàn thân | Đạt đầy đủ |
| 6 | **Xử lý chuỗi thời gian** | Cửa sổ trượt 24 frame (~0.8s) kết hợp tọa độ chuẩn hóa + vận tốc $\Delta P_t$ + gia tốc $\Delta^2 P_t$ + đặc trưng cơ sinh học | Đạt đầy đủ |
| 7 | **Dữ liệu & cải tiến thuật toán** | Bộ sinh dữ liệu động học + tool quay dữ liệu webcam thật (`collect_data.py`), so sánh 3 kiến trúc DL, cải tiến bộ hậu xử lý chống kích hoạt nhầm | Đạt *(khuyến nghị quay thêm 10–15 mẫu thật trước khi bảo vệ)* |
| 8 | **Đánh giá kỹ thuật** | Script đánh giá tự động xuất Accuracy, Macro-F1, Latency, FPS, Confusion Matrix, Ablation FTR (giảm từ 11.5–21% về 0.00%) | Đạt đầy đủ |
| 9 | **Đánh giá trải nghiệm (CV vs truyền thống)** | Tích hợp `TelemetryLogger.gd` tự xuất `playtest_comparison.csv` ghi nhận thời gian, combo, phản chấn, độ trễ CV & FPS mỗi trận | Đạt hạ tầng *(người dùng chơi thực nghiệm để lấy bảng số liệu khảo sát)* |

---

## 3. Tóm Tắt Giải Pháp Kỹ Thuật & Kết Quả Thực Nghiệm

### 3.1. Kiến trúc & Phương pháp Nhận dạng
- **Trích xuất khung xương**: MediaPipe PoseLandmarker Lite (`33` khớp 3D trên ảnh gốc không lật để bảo toàn chính xác tay trái/tay phải).
- **Trích xuất đặc trưng**: Chuẩn hóa bất biến khoảng cách & vóc dáng (`155` đặc trưng/frame ở chế độ Nửa thân, `243` đặc trưng/frame ở chế độ Toàn thân) trên chuỗi `24` frame.
- **Truyền thông thời gian thực**: Python gửi gói tin JSON qua **UDP `127.0.0.1:5055`** tới `CVReceiver.gd` trong Godot 4.7; độ trễ mạng nội bộ `< 1 ms`.

### 3.2. Bảng Tổng Hợp Kết Quả 6 Mô Hình (Stress-Test Nhiễu/Che Khuất/Lệch Pha)

| Chế độ | Mô hình | Tham số | Clean Acc | Stress Acc | Stress Macro-F1 | Latency TB | Model FPS | FTR Gốc → Sau Lọc |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| `upper_body` | `bilstm_attn` | 780,554 | 100.00% | 90.16% | 90.78% | 1.44 ms | 693 | 19.00% → **0.00%** |
| `upper_body` | **`tcn`** | 615,689 | 100.00% | **93.33%** | **93.68%** | 4.38 ms | 228 | 11.50% → **0.00%** |
| `upper_body` | `transformer` | **328,074** | 100.00% | 89.84% | 90.98% | **1.01 ms** | **989** | 15.25% → **0.00%** |
| `full_body` | `bilstm_attn` | 791,818 | 100.00% | 87.94% | 88.83% | 1.73 ms | 580 | 21.00% → **0.00%** |
| `full_body` | **`tcn`** | 626,953 | 100.00% | **97.78%** | **97.74%** | 3.77 ms | 265 | 14.00% → **0.00%** |
| `full_body` | `transformer` | **339,338** | 100.00% | 86.03% | 87.72% | **0.93 ms** | **1,075** | 20.00% → **0.00%** |

**Kết luận chọn mô hình triển khai:**
- **TCN** đạt độ chính xác cao nhất trong điều kiện nhiễu/che khuất ở cả hai chế độ (`93.68%` nửa thân, `97.74%` toàn thân).
- **BiLSTM-Attention** và **Transformer** đạt tốc độ suy luận siêu nhanh (`1.0–1.4 ms`), giúp toàn pipeline (Webcam + MediaPipe + Deep Learning + UDP) vận hành ổn định ~25–30 FPS trên CPU phổ thông không cần GPU rời.
- Bộ hậu xử lý **EMA + Motion Energy Gate + Streak + Cooldown** loại bỏ triệt để tình trạng kích hoạt nhầm (`0.00%` FTR).

---

## 4. Tóm Tắt Thiết Kế Gameplay & Trải Nghiệm Người Chơi

- **Điều khiển 100% không cần bàn phím**: Thế thủ giơ 2 nắm đấm song song (tự động phòng thủ), kéo tay trái tiến, kéo tay phải lùi, kéo 2 tay nhảy, tay phải đấm (combo 3 đòn), tay trái đá (tầm dài + chống nhảy), duỗi thẳng 2 tay né đòn cao, tạo hình chữ thập `+` Siêu Nhân Điện Quang bắn Tia năng lượng toàn map.
- **Chiều sâu chiến thuật**:
  - Thanh **Thể Lực** chống spam nút (di chuyển không tốn thể lực, trừ khi dính Debuff của Boss 3/4).
  - Thanh **Stress** riêng từng Boss (`105 → 195`): đánh cạn Stress khiến Boss mất khả năng thủ để xả Tia Điện Quang toàn map; ngược lại người chơi cạn thanh Thủ sẽ bị **Choáng**.
  - **Nhịp chuẩn bị 1–4 nhịp** tỷ lệ theo tầm đánh kèm **Placeholder 3D** ngay trên đầu Boss, kết hợp **Đòn giả (Feint)** và **Boss Ulti Toàn Map 5 nhịp** (đỡ đúng 1/4 nhịp đỏ thật để hủy Ulti & phản sát thương).
- **3 Chế độ chơi**: Arcade Cốt Truyện 1v1 (4 Boss BO3 + Võ đường nâng cấp 6 nhánh), Tập Luyện CV (Training), và Local PvP 1v1.

---

## 5. Khung Đánh Giá So Sánh Trải Nghiệm (CV vs Bàn Phím)

Khi tiến hành thử nghiệm người dùng (khuyến nghị 5–10 người chơi thử mỗi người 2 chế độ: **Webcam CV** và **Bàn phím**), hệ thống tự động ghi lại các chỉ số định lượng vào `user://playtest_comparison.csv`:

| Chỉ số so sánh | Điều khiển Bàn phím (Baseline) | Điều khiển Webcam CV (Nửa thân) | Ý nghĩa phân tích |
|---|---|---|---|
| Thời gian thắng Boss (giây) | *(Ghi từ CSV)* | *(Ghi từ CSV)* | Đo hiệu quả thực thi hành động |
| Max Combo & Số lần Phản Chấn | *(Ghi từ CSV)* | *(Ghi từ CSV)* | Đánh giá độ nhạy nhịp & khả năng phối hợp đòn |
| Độ trễ CV trung bình (ms) & FPS | — | *(Ghi từ CSV)* | Chứng minh tính thời gian thực khi tích hợp game |
| Mức độ nhập vai / thú vị (thang 1–5) | *(Khảo sát người chơi)* | *(Khảo sát người chơi)* | Đánh giá trải nghiệm tương tác tự nhiên |
| Mức độ mệt mỏi / dễ làm quen (1–5) | *(Khảo sát người chơi)* | *(Khảo sát người chơi)* | So sánh lợi thế của chế độ Nửa thân so với Toàn thân |

---

## 6. Hạn Chế & Hướng Phát Triển

- **Hạn chế hiện tại**:
  - Tập dữ liệu huấn luyện khởi tạo từ bộ sinh chuỗi động học 3D; cần bổ sung tập quay webcam thật đa người dùng (nhiều góc ánh sáng và vóc dáng) bằng `collect_my_data.bat` để tăng tối đa độ khái quát ngoài đời thực.
  - Chế độ PvP hiện hỗ trợ đấu 2 người trên cùng máy (Local PvP); PvP qua mạng (Online) hoặc sử dụng 2 webcam độc lập chưa kích hoạt.
- **Hướng phát triển tiếp theo**:
  - Thu thập tập dữ liệu thực tế lớn hơn (5–10 người tham gia) và lượng tử hóa mô hình sang **ONNX / TorchScript** để giảm thêm độ trễ CPU.
  - Mở rộng **Local PvP** thành **Online PvP (WebSocket/ENet)** hoặc **Dual-Camera 2-Player CV** (mỗi người một webcam hoặc multi-person pose tracking trên cùng khung hình).
  - Bổ sung hệ thống âm thanh võ thuật (SFX đấm, đá, roi quất, bom nổ, tia điện quang và nhạc nền theo từng chương).

---

## 7. Cập Nhật Hoàn Thiện Kiến Trúc & Kiểm Chứng Cuối (Plans 01–06)

Sau báo cáo ban đầu, toàn bộ dự án đã được nâng cấp và chuẩn hóa theo 7 kế hoạch trong `docs/plans/MASTER_PLAN.md`:
1. **Tổ chức & Tài nguyên CC0 (Plan 01)**: Cô lập tệp cũ vào `_archive_legacy/`, nạp 513 asset CC0 mới vào `godot_game/assets_new/` (Quaternius 3D, Kenney UI & SFX, font ChakraPetch/BeVietnamPro, 3 track BGM `.ogg`).
2. **Gameplay, Vật lý, Map 3D & Shader (Plan 02 & 02B)**: Khớp hitbox theo pha vung đòn, nâng cấp `ArenaBuilder.gd` với 7 nhóm node, tường vật lý & 2 cổng hologram biên map (`arena_boundary_barrier.gdshader`), mặt đường ướt phản chiếu neon (`wet_cyber_asphalt.gdshader`), mốc cự ly footsies, decorative wear tất định (`<= 18` mảng opaque) và kiểm chứng `48` tổ hợp (`4 theme x 12 seed`).
3. **UI/UX Design System (Plan 03)**: Tách token và helper dùng chung sang `UIDesignTokens.gd`, thêm điều hướng focus bàn phím cho toàn bộ modal và cây kỹ năng `SkillTreeCanvas.gd`.
4. **Âm thanh & Nhạc thích ứng (Plan 04)**: Thêm `AudioEffectLimiter` trên bus `Master`, crossfade BGM 2 kênh mượt khi đổi màn hoặc Low-HP (`< 30%` HP), bổ sung SFX bước chân & đáp đất trong `Fighter.gd`, và dọn stream sạch khi thoát game (`HeadlessSmokeTest.tscn` thoát **0 leak**).
5. **CV & MediaPipe (Plan 05)**: Tiền xử lý CLAHE thích ứng thiếu sáng trong `pose_extractor.py`, tinh chỉnh cooldown combo `PUNCH`/`KICK` và EMA post-processor, vẽ khung định hướng + badge `[C] Calibrate` trên `draw_hud()`.
   - Kết quả đo `evaluate.py --mode upper_body`: **TCN** đạt `Acc = 93.33%`, `Macro-F1 = 93.68%`, `Lat = 3.21 ms` (`311.5 FPS`), `FTR: 11.50% -> 0.00%`; `test_e2e.py` pass **9/9** trên cả 6 checkpoint.
6. **Kiểm thử tự động (Plan 06)**: `check_godot_project.py` báo `0 errors, 0 warnings` (`548` file); `compile_shaders.gd` biên dịch sạch `2` shader; `verify_arenas.gd` pass `48/48` plan; `HeadlessSmokeTest.tscn` chạy trọn 4 chương với **0 SCRIPT ERROR** và **0 ObjectDB leak**.

---

*Tài liệu chi tiết kèm theo:*  
- Báo cáo Gameplay chi tiết: [01_Bao_Cao_Gameplay.md](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/reports/01_Bao_Cao_Gameplay.md)  
- Báo cáo Kỹ thuật chi tiết: [02_Bao_Cao_Ky_Thuat.md](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/reports/02_Bao_Cao_Ky_Thuat.md)  
- Số liệu & Biểu đồ thực nghiệm: [evaluation_report_upper_body.md](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/cv_engine/reports/evaluation_report_upper_body.md), [evaluation_report_full_body.md](file:///C:/Users/Admin/Documents/Thị%20Giác%20Máy%20Tính/quyen_vuong_duong_pho/cv_engine/reports/evaluation_report_full_body.md)
