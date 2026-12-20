# KỊCH BẢN SLIDE THUYẾT TRÌNH ĐỒ ÁN: QUYỀN VƯƠNG ĐƯỜNG PHỐ
**Đề tài (Chủ đề 12):** Quyền Vương Đường Phố — Game Hành Động Đối Kháng 3D Ứng Dụng Thị Giác Máy Tính  
**Công nghệ cốt lõi:** Godot 4.7 (Forward+ / GDScript 2.0) • Python • MediaPipe Hands (21 điểm) & PoseLandmarker (33 khớp) • PyTorch (`BiLSTM-Attn`, `TCN`, `Temporal Transformer`) • UDP Real-time Bridge  
**Thư mục ảnh minh họa đi kèm:** `images/`

> **Hướng dẫn trình bày:** Bộ slide tinh gọn gồm **8 slide** (ước lượng trình bày ~8–10 phút), chia làm 4 phần: **(1) Tổng quan & Cốt truyện 4 Chương (Slide 1–3)**, **(2) Điều khiển CV, Chiến đấu & Boss AI (Slide 4–5)**, **(3) Kỹ thuật Thị giác máy tính & Game 3D Godot 4.7 (Slide 6–7)**, **(4) Kiểm chứng & Tổng kết (Slide 8)**. Các đường dẫn ảnh trong `images/` giữ nguyên theo kho ảnh chụp trực tiếp từ game để dễ chèn vào PowerPoint / Canva / Google Slides.

---

## SLIDE 1 — TRANG BÌA (TITLE SLIDE)
- **Tiêu đề chính:** QUYỀN VƯƠNG ĐƯỜNG PHỐ
- **Tiêu đề phụ:** Game Hành Động Đối Kháng 3D Ứng Dụng Thị Giác Máy Tính (Chủ đề 12)
- **Thông tin hiển thị:**
  - Môn học: Thị Giác Máy Tính
  - Engine & AI: Godot 4.7 (Forward+) • Python • MediaPipe & PyTorch
  - Chế độ điều khiển: Song song Cử chỉ Bàn tay qua Webcam (CV) & Bàn phím
- **Ảnh minh họa:** `images/slide_01_man_hinh_chinh_title.png` *(Màn hình Title Screen nền 3D Phố Đêm Bến Cảng với giao diện chọn võ sĩ & chế độ chơi)*
- **Lời thuyết trình (Speaker Notes):**
  > Xin chào thầy/cô và các bạn. Hôm nay nhóm xin trình bày đồ án **Quyền Vương Đường Phố (Chủ đề 12)** — tựa game đối kháng 3D góc nhìn 2.5D trên **Godot 4.7**, cho phép người chơi tung đòn đấm, đá, phòng thủ, né đòn và bắn tia năng lượng trực tiếp bằng **cử chỉ bàn tay qua webcam** theo thời gian thực.

---

## SLIDE 2 — ĐẶT VẤN ĐỀ, MỤC TIÊU & BỐI CẢNH CỐT TRUYỆN
- **Tiêu đề:** Bài Toán Điều Khiển Webcam & Bối Cảnh Giải Cứu Tân Cảng
- **Nội dung trên slide (2 cột):**
  - **Đặt vấn đề & Mục tiêu (CV × Game 3D):**
    - Camera tự do 360° qua webcam khó điều khiển và dễ gây mỏi tay trước laptop → chọn lối chơi **2.5D Street Fighter** trên 1 làn chiến đấu (`x ∈ [-7.0, +7.0]`, `z = 0`).
    - **Thị giác máy tính:** Nhận dạng **9 hành động** thời gian thực qua **MediaPipe Hands 21 điểm** (giữ tư thế tĩnh `~140ms`) và nghiên cứu chuỗi thời gian **PoseLandmarker 33 khớp (`BiLSTM-Attn`, `TCN`, `Transformer`)**.
    - **Game 3D:** Hoàn chỉnh chiến dịch **4 chương**, 4 Boss cơ chế riêng, Võ đường 10 nút và hệ thống ghi log thực nghiệm CV vs Bàn phím.
  - **Cốt truyện mở đầu (`StoryData.gd` + `DialoguePopup.gd`):**
    - **Tập Đoàn Bóng Tối** phát tán **huyết thanh biến dị** tại thành phố **Tân Cảng**.
    - Võ sư trẻ mang sức mạnh **Điện Quang** cùng **Ông Ba (Gác Cảng)** và **Y Tá Linh** tiến công qua 4 địa bàn, kích hoạt hội thoại tự động ở 4 mốc (`ON_GAME_START`, `ON_CHAPTER_START`, `ON_BOSS_SPAWN`, `ON_BOSS_DEFEATED`).
- **Ảnh minh họa:**
  - `images/slide_02a_menu_chon_nhan_vat_pvp.png` *(Menu chọn đấu sĩ P1/P2 và 3 chế độ chơi)*
  - `images/slide_03a_cot_truyen_mo_dau.png` *(Hộp thoại mở đầu cốt truyện trên nền Tân Cảng về đêm)*
- **Lời thuyết trình:**
  > Để việc điều khiển qua webcam nhạy và không mỏi tay, nhóm chọn góc nhìn ngang 2.5D giúp người chơi chỉ cần giữ các tư thế tay gọn nhẹ trước camera laptop. Trò chơi dẫn dắt người chơi qua cốt truyện 4 chương giải cứu thành phố Tân Cảng khỏi âm mưu huyết thanh biến dị của Tập Đoàn Bóng Tối.

---

## SLIDE 3 — CHIẾN DỊCH 4 CHƯƠNG & 4 BOSS CƠ CHẾ RIÊNG
- **Tiêu đề:** Hành Trình 4 Chương: Từ Bến Cảng Đêm Đến Đại Lộ Hoàng Hôn
- **Nội dung trên slide (Lưới 4 card theo chương):**
  - **Chương 1 — Phố Đêm Bến Cảng (`harbor_night`):**
    - **Boss 1: Ám Ảnh Đỏ** *(HP `360`, Stress `105`, Thưởng `140 SP`)* — Sát thủ **Roi Điện tầm 4.4m** (Roi thấp cam → **Nhảy**, Roi cao xanh → **Cúi né**) + Ulti 5 nhịp.
  - **Chương 2 — Ngã Tư Thép Đỏ (`industrial_crossroads`):**
    - **Boss 2: Bác Sĩ Cuồng Nộ** *(HP `420`, Stress `120`, Thưởng `180 SP`)* — Chủ động **lùi giữ tầm 5.4m**, luân phiên ném **3 bom vị trí người chơi** và **3 bom chặn trước mặt**, kèm Ulti 5 nhịp.
  - **Chương 3 — Trạm Y Tế Ngầm (`underground_clinic`):**
    - **Boss 3: Huyết Độc Sư** *(HP `480`, Stress `155`, Thưởng `230 SP`)* — Tung **Sóng Độc Toàn Map** khiến ngay cả **di chuyển cũng tiêu hao Thể Lực**.
  - **Chương 4 — Đại Lộ Hoàng Hôn (`grand_boulevard`):**
    - **Trùm Cuối: Đại Ca Bóng Tối** *(Stress `195`, Thưởng `400 SP`)* — Hội tụ Roi Hắc Ám thấp/cao, Mưa 3 Bom, **Phase 2 Cuồng Nộ** và **Ulti Toàn Map 5 Nhịp**.
- **Ảnh minh họa (gợi ý bố cục 2×2):**
  - `images/slide_04a_chuong_1_boss_am_anh_do.png` *(Chương 1 — Boss Ám Ảnh Đỏ)*
  - `images/slide_04b_chuong_2_boss_bac_si_cuong_no.png` *(Chương 2 — Boss Bác Sĩ Cuồng Nộ)*
  - `images/slide_05a_chuong_3_boss_huyet_doc_su.png` *(Chương 3 — Boss Huyết Độc Sư)*
  - `images/slide_05b_chuong_4_trum_cuoi_dai_ca_bong_toi.png` *(Chương 4 — Trùm Cuối Đại Ca Bóng Tối)*
- **Lời thuyết trình:**
  > Mỗi chương sở hữu bối cảnh và Boss với chiến thuật riêng: từ roi điện tầm dài ở Chương 1, mưa 3 quả bom ở Chương 2, lời nguyền hút thể lực khi bước đi ở Chương 3, cho tới Trùm Cuối ở Chương 4 kết hợp toàn bộ kỹ năng cùng Phase 2 Cuồng Nộ.

---

## SLIDE 4 — ĐIỀU KHIỂN 9 TƯ THẾ TAY (CV) & 3 CHẾ ĐỘ CHƠI
- **Tiêu đề:** Điều Khiển Không Cần Phím — 9 Tư Thế Tay Tĩnh & Trải Nghiệm Đa Chế Độ
- **Nội dung trên slide:**
  - **9 tư thế tay cố định (`config.py`):**
    - `IDLE` *(2 tay nắm đấm)* • `MOVE_FORWARD` (`D` — *Nắm phải + xòe/chỉ trái*) • `MOVE_BACK` (`A` — *Nắm trái + xòe/chỉ phải*)
    - `JUMP` (`W` — *2 tay xòe hướng lên*) • `DUCK` (`S` — *2 tay xòe hướng xuống*)
    - `PUNCH` (`J` — *Nắm phải giơ cao / trỏ phải*) • `KICK` (`K` — *Tay trái chữ `V` 2 ngón*)
    - `SPECIAL_BEAM` (`L` — *2 tay giao dấu `+`*) • `BLOCK` (`Space` — *Bắt chéo cổ tay chữ `X`*)
  - **3 Chế độ chơi:**
    - **Arcade Cốt Truyện (BO3)** • **Tập Luyện CV (Training)** làm quen cử chỉ với Hình Nộm • **Đối Kháng 2 Người (Local PvP)** (P1 dùng Webcam CV / phím trái, P2 dùng phím phải; phân biệt trang phục `HERO_OUTFIT` vs `P2_PVP_OUTFIT`).
- **Ảnh minh họa:**
  - `images/slide_06a_bang_cu_chi_9_dong_tac.png` *(Bảng hướng dẫn 9 cử chỉ tay & phím tắt)*
  - `images/slide_06b_che_do_tap_luyen_training.png` *(Chế độ Tập Luyện CV)*
  - `images/slide_10a_doi_khang_2_nguoi_local_pvp.png` *(Màn đấu Local PvP 1v1)*
- **Lời thuyết trình:**
  > Người chơi điều khiển nhân vật qua 9 tư thế bàn tay trực quan như chữ V để đá, chữ X để phòng thủ và dấu cộng để bắn Tia Điện Quang, chỉ cần giữ khoảng 140ms. Game cung cấp đầy đủ chế độ Cốt truyện, Tập luyện CV và Đối kháng 2 người trên cùng máy.

---

## SLIDE 5 — CƠ CHẾ CHIẾN ĐẤU, BOSS AI & VÕ ĐƯỜNG NÂNG CẤP
- **Tiêu đề:** Chiến Thuật Footsies, Boss AI 9 Trạng Thái & Cây Kỹ Năng 10 Nút
- **Nội dung trên slide:**
  - **Phân tầng tầm đánh, Thể lực & Thanh Stress:**
    - **Đấm (`1.70–1.88m`):** Combo Jab → Hook → Uppercut (`18` Thể lực); **Đá (`2.65–2.90m`):** Tầm dài + **Anti-Air** (`2.95–3.10m`, `24` Thể lực); **Tia Điện Quang (`15m`):** Tiêu hao EX, đấu chưởng toàn map.
    - Di chuyển **0 Thể lực** (trừ khi dính Debuff), đánh tốn Thể lực để chống spam. Phá cạn **Stress** làm Boss **Vỡ Stress 6.5 giây** (mất khả năng thủ, ăn trọn combo & Tia Điện Quang).
  - **Boss AI (`EnemyAI.gd` — FSM 9 trạng thái):**
    - `FOOTSIES`, `APPROACH`, `RETREAT`, `BLOCKING`, `WINDUP`, `FEINT_PAUSE`, `RECOVER`, `ULTI_CHARGE`, `ULTI_BEAT`.
    - Báo trước **`1–4` nhịp** (`0.52s`/nhịp) qua `Label3D` trên đầu Boss + **Đòn Giả (Feint)** chớp tím; **Ulti 5 nhịp** (`1.05s`/nhịp) đòi hỏi **Thủ (`BLOCK`) đúng 1 nhịp Đỏ thật** để hủy Ulti & phản sát thương lớn.
  - **Võ Đường 10 Nút (`GameState.gd` & `SkillTreeCanvas.gd`):**
    - Lưu tự động (`user://quyen_vuong_save.json`) bằng **SP** (thất bại vẫn nhận `+40 SP`). Gồm 1 nút gốc + 3 nhánh × 3 tầng: **Công** (*Long Quyền Đỉnh*), **Thủ** (*Phản Chấn Tối Thượng*) và **Khí** (*Kháng Độc `-45%`*, *Siêu Điện Quang Xuyên Thủ*).
- **Ảnh minh họa:**
  - `images/slide_07b_cu_da_tam_xa_va_vo_stress.png` *(Cú đá tầm xa phá thủ làm Boss Vỡ Stress)*
  - `images/slide_08b_boss_ulti_5_nhip_phan_chan.png` *(Cảnh báo Boss Ulti 5 nhịp & pha Phản chấn)*
  - `images/slide_09a_tuyet_ky_tia_dien_quang.png` *(Tuyệt kỹ Tia Điện Quang `+` toàn sàn)*
  - `images/slide_09b_vo_duong_cay_ky_nang_10_nut.png` *(Giao diện Võ đường 10 nút 3 nhánh)*
- **Lời thuyết trình:**
  > Về chiến đấu, người chơi phải giữ khoảng cách hợp lý để phá vỡ thanh Stress trong 6.5 giây trước khi xả sát thương, đồng thời đọc nhịp chuẩn bị 1–4 nhịp và canh phản chấn đúng nhịp đỏ thật trong chiêu Ulti 5 nhịp của Boss. Điểm SP sau mỗi trận dùng để mở khóa cây kỹ năng 10 nút tại Võ đường.

---

## SLIDE 6 — KIẾN TRÚC KỸ THUẬT & PIPELINE MEDIAPIPE HANDS 21 ĐIỂM
- **Tiêu đề:** Kiến Trúc Tách Tiến Trình (UDP Bridge) & Nhận Dạng Bàn Tay Thời Gian Thực
- **Nội dung trên slide:**
  - **Kiến trúc tách biệt Python CV (~30 FPS) ↔ Godot 4.7 (60 FPS):**
    - Godot tự khởi chạy tiến trình Python ẩn (`--embedded`) và tự fallback sang bàn phím nếu thiếu webcam.
    - **3 cổng UDP nội bộ:** `5055` (JSON hành động, độ trễ `< 1 ms`), `5056` (ảnh JPEG `240×180` + khung xương lên khung **PiP Webcam**), `5057` (lệnh điều khiển ngược `RESET`, `QUIT`).
    - **Hợp nhất đầu vào (`UnifiedInputManager.gd`):** Logic **OR** song song Bàn phím + Camera, quy tắc **Anti-IDLE Overwrite** và bộ chống dội dùng chung.
  - **Pipeline `cv_engine` (`HandExtractor` + `HandGestureClassifier` + `PoseHoldTimer`):**
    - Luồng đọc webcam riêng (`ThreadedCamera`), trích xuất tối đa 2 tay × **21 điểm khớp** (`hand_landmarker.task`).
    - Phân loại hình học bất biến theo tỷ lệ khoảng cách tới cổ tay (`WRIST = 0`), trục bàn tay (`WRIST → MIDDLE_MCP`) và tương quan 2 tay (`+`, `X`).
    - **`PoseHoldTimer`:** Đòn xung giữ **`140–160ms`** + cooldown; tư thế duy trì phản hồi nhanh **`60–80ms`**.
- **Ảnh minh họa:**
  - `images/slide_11_giao_dien_hud_va_khung_cv.png` *(Giao diện HUD đầy đủ kèm khung PiP Webcam góc trái dưới)*
  - `images/slide_12_cv_khung_xuong_21_diem_demo.png` *(Minh họa khung xương 21 điểm MediaPipe Hands & thanh Hold Progress)*
- **Lời thuyết trình:**
  > Hệ thống tách riêng tiến trình Python CV và Godot 4.7 qua 3 cổng UDP để camera ~30 FPS không làm tụt khung hình 60 FPS của game, đồng thời kết hợp tín hiệu phím và camera bằng logic OR với cơ chế Anti-IDLE Overwrite. Phía CV trích xuất 21 điểm khớp bàn tay bất biến tỷ lệ và lọc nhiễu qua `PoseHoldTimer`.

---

## SLIDE 7 — HỌC SÂU CHUỖI THỜI GIAN & ĐỒ HỌA 3D GODOT 4.7
- **Tiêu đề:** Nghiên Cứu Temporal Action Recognition & Kiến Trúc Game 3D Godot 4.7
- **Nội dung trên slide (2 cột):**
  - **Học sâu chuỗi thời gian (`T = 24 frame`, PoseLandmarker 33 khớp):**
    - Đặc trưng tọa độ chuẩn hóa + vận tốc $\Delta P_t$ + gia tốc $\Delta^2 P_t$ + góc cơ sinh học (`155d` nửa thân / `243d` toàn thân).
    - **Stress-test** (nhiễu $\sigma \in [0.022, 0.048]$, lệch pha $\pm 6$ frame, che khuất khớp):
      - **`TCN` (Dilated Conv1D):** **`93.68%` Macro-F1** (Nửa thân) & **`97.74%` Macro-F1** (Toàn thân).
      - **`Temporal Transformer`:** Nhẹ nhất (`328K` tham số, **`1.01 ms`** CPU, ~`989` Model FPS).
      - **`BiLSTM-Attention`:** Cân bằng tốt (`90.78%` F1, `1.44 ms`).
    - **Bộ hậu xử lý (`EMA + Motion Energy Gate + Hysteresis + Cooldown`):** Giảm **FTR** trên 400 cửa sổ nhiễu từ `11.50%–21.00%` xuống **`0.00%`**.
  - **Đồ họa & Âm thanh 3D Godot 4.7 Forward+:**
    - **Hoạt ảnh 65 xương (`FighterAnimator.gd` + `OutfitBuilder.gd`):** Nội suy `slerp` cho 19 trạng thái + trang phục gắn xương `BoneAttachment3D`.
    - **Sân đấu 4 chủ đề (`ArenaBuilder.gd`):** Sinh theo `THEME_SEEDS`, khán giả NPC, mặt đường ướt phản chiếu (`wet_cyber_asphalt.gdshader`), rào hologram (`arena_boundary_barrier.gdshader`), thanh năng lượng (`ui_energy_bar.gdshader`) và `SoundManager` crossfade BGM thích ứng.
- **Ảnh minh họa:**
  - `images/slide_13a_bieu_do_so_sanh_mo_hinh.png` *(Biểu đồ so sánh BiLSTM-Attn, TCN, Transformer)*
  - `images/slide_13b_ma_tran_nham_lan_tcn.png` *(Ma trận nhầm lẫn TCN trên 9 hành động)*
  - `images/slide_14b_san_dau_3d_va_shader_neon.png` *(Đấu trường 3D với mặt đường ướt neon & cổng hologram)*
- **Lời thuyết trình:**
  > Ở hướng nghiên cứu học sâu chuỗi thời gian 24 frame trên 33 khớp, mô hình TCN đạt độ bền vững cao nhất tới 97.74% Macro-F1 toàn thân và bộ hậu xử lý triệt tiêu hoàn toàn tỷ lệ kích hoạt nhầm về 0.00%. Song song đó, phía Godot 4.7 xây dựng hoạt ảnh 65 xương, 4 đấu trường theo seed cùng hệ thống shader phản chiếu neon và âm thanh thích ứng.

---

## SLIDE 8 — KIỂM THỬ TỰ ĐỘNG, TELEMETRY & TỔNG KẾT
- **Tiêu đề:** Kiểm Chứng Tự Động, Thực Nghiệm CV vs Bàn Phím & Hướng Phát Triển
- **Nội dung trên slide:**
  - **Kiểm thử tự động & Thực nghiệm (`TelemetryLogger.gd`):**
    - `check_godot_project.py` (`0 errors, 0 warnings`), `compile_shaders.gd`, `verify_arenas.gd` (`48/48` cấu hình sân đấu), `HeadlessSmokeTest.tscn` (chạy trọn 4 chương với `0 SCRIPT ERROR`, `0 ObjectDB leak`), `test_e2e.py` (**9/9** cử chỉ tay & UDP).
    - Tự động xuất `user://playtest_comparison.csv` thống kê chế độ chơi, thời gian qua màn, Max Combo, số lần Phản chấn, độ trễ CV (ms) và FPS.
  - **Tổng kết & Hướng phát triển:**
    - **Đạt được:** Game đối kháng 3D 4 chương hoàn chỉnh điều khiển qua MediaPipe Hands; kiểm chứng TCN đạt `93.68%–97.74%` Macro-F1 và `0.00%` FTR.
    - **Hạn chế:** Local PvP mới hỗ trợ 1 webcam (P1) + bàn phím (P2); cần thu thêm dữ liệu thực tế đa ánh sáng qua `collect_my_data.bat`.
    - **Mở rộng:** Lượng tử hóa mô hình sang **ONNX / TorchScript**; hỗ trợ **Online PvP (ENet/WebSocket)** hoặc **Dual-Camera 2-Player CV**.
- **Ảnh minh họa:**
  - `images/slide_15_man_hinh_ket_thuc_thong_ke.png` *(Màn hình tổng kết thống kê Combo, Phản chấn & độ trễ CV)*
  - `images/slide_16_ket_thuc_chien_thang_toan_do.png` *(Cảnh kết thúc chiến dịch Chương 4: Bình minh trên Tân Cảng)*
- **Lời thuyết trình:**
  > Dự án được kiểm chứng đồng bộ bằng các bài test tự động từ Python đến Godot chạy trọn 4 chương với 0 lỗi rò rỉ bộ nhớ, đồng thời tự động ghi CSV so sánh giữa điều khiển webcam và bàn phím. Trong tương lai, nhóm hướng tới lượng tử hóa ONNX và mở rộng chế độ PvP hai người cùng dùng camera hoặc đấu qua mạng. Xin cảm ơn thầy/cô và các bạn đã lắng nghe!
