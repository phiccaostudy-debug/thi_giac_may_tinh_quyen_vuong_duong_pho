# Quyền Vương Đường Phố — Chủ Đề 12 (Thị Giác Máy Tính)

Đồ án game hành động đối kháng 3D ứng dụng **Nhận dạng cử chỉ bàn tay 21 điểm theo thời gian thực**, xây dựng trên **Godot 4.7** + **Python (MediaPipe Hands)**.

---

## 1. Cấu Trúc Dự Án

```text
quyen_vuong_duong_pho/
├── start_game.bat              # Khởi chạy game 3D Godot 4.7 (tự động bật Webcam MediaPipe Hands + PiP)
├── start_cv_hands.bat          # Chạy riêng cửa sổ debug MediaPipe Hands (tùy chọn)
├── cv_engine/                  # Hệ thống Thị giác máy tính (MediaPipe Hands 21 điểm)
│   ├── config.py               # Định nghĩa 9 hành động, kết nối 21 khớp tay & UDP :5055
│   ├── hand_extractor.py       # Wrapper MediaPipe Hands (max_num_hands=2, phân biệt Left/Right)
│   ├── hand_gesture_classifier.py # Phân loại 9 cử chỉ bàn tay + làm mượt EMA + tính tốc độ thúc Z
│   ├── postprocess.py          # Hậu xử lý chống nhiễu (EMA + Confirmation + Cooldown)
│   ├── realtime_controller.py  # Đọc camera đa luồng -> MediaPipe Hands -> UDP :5055 & PiP :5056
│   ├── test_e2e.py             # Kiểm thử toàn bộ 9 cử chỉ bàn tay, debouncing & UDP JSON
│   └── pose_models/            # Cache mô hình hand_landmarker.task
└── godot_game/                 # Game 3D Godot 4.7
    ├── assets/                 # 48 mô hình .glb (Nhân vật 65 xương, Đường phố, Bệnh viện ngầm)
    ├── scenes/Main.tscn
    └── scripts/
        ├── GameState.gd        # Chiến dịch 4 chương, điểm SP & nâng cấp nhân vật
        ├── CVReceiver.gd       # Tự động khởi chạy CV Engine + nhận UDP :5055 & PiP :5056
        ├── UnifiedInputManager.gd # Hợp nhất song song Bàn phím + Camera (OR logic, chống ghi đè IDLE)
        ├── TelemetryLogger.gd  # Ghi log CSV so sánh trải nghiệm CV vs Bàn phím
        ├── FighterAnimator.gd  # Hoạt ảnh 65 xương thủ tục cho toàn bộ đòn thế
        ├── Fighter.gd          # Chiến đấu, đỡ đòn, phản chấn (Perfect Parry), phá thủ, VFX 3D
        ├── PlayerController.gd # Điều khiển song song Webcam CV + Bàn phím + Chuỗi Combo
        ├── EnemyAI.gd          # AI 4 loại địch + 4 Boss cuối màn (có Phase 2 Cuồng Nộ)
        ├── ArenaBuilder.gd     # Dựng 4 màn chơi 3D riêng biệt từ asset đã tải
        ├── HUD.gd              # Menu, cốt truyện, PiP Webcam 21 điểm, Võ đường nâng cấp
        └── Main.gd             # Điều phối màn chơi, sóng địch, camera & rung chấn
```

---

## 2. Danh Sách 9 Tư Thế Bàn Tay Cố Định (MediaPipe Hands — 21 Điểm)

> **Nguyên tắc:** Không cần di chuyển tay hay đấm mạnh về phía camera. Chỉ cần **giữ đúng tư thế bàn tay/ngón tay** trong ~`140ms` (hoặc giữ liên tục với `IDLE`, `MOVE`, `BLOCK`, `DUCK`) là kích hoạt chiêu thức ngay.

| # | Mã hành động | Tên tiếng Việt | Phím P1 | Phím P2 (PvP) | Tư thế tay cố định (Chỉ giữ tư thế, không cần di chuyển) |
|---:|---|---|---|---|---|
| 0 | `IDLE` | Thế thủ | — | — | **Hai nắm đấm cố định:** Cả 2 tay nắm chặt (4 ngón gập vào lòng bàn tay), giữ đứng yên. |
| 1 | `MOVE_FORWARD` | Tiến tới | `D` | `→` | **Nắm đấm phải + Xòe/Chĩa tay trái:** Tay phải giữ nắm đấm, tay trái **duỗi thẳng ngón trỏ** (hoặc xòe mở bàn tay trái). |
| 2 | `MOVE_BACK` | Lùi lại | `A` | `←` | **Nắm đấm trái + Xòe/Chĩa tay phải:** Tay trái giữ nắm đấm, tay phải **duỗi thẳng ngón trỏ** (hoặc xòe mở bàn tay phải). |
| 3 | `JUMP` | Nhảy lên | `W` | `↑` | **Hai bàn tay xòe mở hướng lên:** Giữ cố định **cả 2 lòng bàn tay xòe 5 ngón** (các đầu ngón tay hướng lên trên). |
| 4 | `PUNCH` | Đấm (Combo 3 đòn) | `J` | `Num1` / `N` | **Giữ cố định 1 nắm đấm phải giơ cao / chỉ ngón trỏ phải:** Giữ tay phải nắm đấm giơ cao (tay trái hạ/mở) hoặc chĩa ngón trỏ phải để tung đòn (giữ tiếp để nối combo 3 đòn). |
| 5 | `KICK` | Đá / Đá Bay | `K` | `Num2` / `M` | **Giữ cố định tư thế 2 ngón tay trái (`V` / Kiếm):** Tay trái duỗi thẳng **ngón trỏ + ngón giữa** (các ngón còn lại gập lại). Tự động Đá bay nếu đang trên không. |
| 6 | `SPECIAL_BEAM` | Chiêu Điện Quang (`+`) | `L` | `Num3` / `P` | **Giữ cố định dấu cộng `+`:** Tay phải xòe dựng đứng (`↑`), tay trái xòe nằm ngang (`→`) giao nhau tạo hình dấu **`+`**. |
| 7 | `BLOCK` | Phòng thủ / Phản chấn | `Space` | `Num0` / `/` | **Giữ cố định chữ `X`:** Bắt chéo hai cổ tay/cánh tay tạo thành hình chữ **`X`** trước camera. |
| 8 | `DUCK` | Né tầm cao | `S` | `↓` | **Giữ cố định hai lòng bàn tay úp xuống:** Xòe cả 2 bàn tay, **các đầu ngón tay hướng xuống dưới**. |

---

## 3. Cơ Chế Chiến Thuật Tầm Đánh, Thanh Stress & Boss Ulti
- **Game về tầm đánh (Spacing / Footsies)**:
  - **Đấm (`PUNCH` — 1.68m)**: tầm ngắn nhất, ra đòn nhanh, gây sát thương dồn và tụt Stress mạnh khi áp sát thành công.
  - **Đá (`KICK` — 2.55–2.78m)**: tầm trung xa hơn, dùng để cấu rỉa và ép Stress từ khoảng cách an toàn.
  - **Tia Điện Quang (`SPECIAL_BEAM` — Toàn map 12m)**: bắn xuyên toàn sàn, nhưng nếu Boss đang ở trạng thái **Tỉnh (còn thanh Stress)**, Boss sẽ chủ động đỡ được Tia Điện Quang!
- **Thanh Stress (Cho cả Người Chơi lẫn Boss/Quái)**:
  - Còn thanh Stress (**TỈNH**): vừa tấn công vừa phòng thủ được.
  - Hết thanh Stress (**VỠ STRESS**, kéo dài 6.5 giây): **vẫn có thể tấn công nhưng KHÔNG THỂ THỦ** — đây là thời điểm vàng để tung combo và bắn **Tia Điện Quang toàn map** xuyên thẳng Boss!
- **Đòn Giả (Feint — "Tưởng đánh mà không đánh"), Thả Bom & Đánh Dài**:
  - Quái/Boss có vệt tầm đánh hiển thị trên sàn (dài tới 3.2–4.0m) để người chơi căn nhịp lùi/tiến phản công, có **đòn giả chớp tím** để lừa thủ sớm, và **thả bom sàn đấu (`HazardBomb.gd`)** buộc phải di chuyển hoặc nhảy né.
- **Boss Ulti Toàn Map (5 Nhịp — Random 1/4 Nhịp Thật)**:
  - Boss thực hiện chuỗi 5 nhịp đánh (chỉ **1 nhịp ngẫu nhiên trong 4 nhịp đầu** là **Đánh Thật** chớp đỏ, các nhịp còn lại là **Nhịp Giả** chớp vàng).
  - **Đỡ (`BLOCK`) đúng nhịp đánh thật** → **Hủy ngay Ulti toàn map + gây sát thương phản đòn & phá Stress lớn cho Boss!**
  - Nếu đỡ nhầm nhịp giả sẽ bị mất Stress; nếu bỏ lỡ nhịp thật, Boss tung **Sóng Chấn Động Toàn Map** (chỉ có thể **Nhảy lên** đúng lúc để né).

### Các chế độ chơi & Trang phục
- **Trang phục võ thuật 3D gắn xương (`OutfitBuilder.gd`)**: Toàn bộ đấu sĩ từ bộ base-mesh *Fantasy Races* được trang bị đầy đủ áo võ phục/giáp tay không, quần võ thuật, đai lưng, băng trán kiểu Ryu, băng cổ tay, găng đấu và giày chiến đấu theo từng tông màu riêng.
- **1. Arcade Cốt Truyện 1v1 (BO3 — 5 Trận / 4 Chương)**:
  1. *Chương 1 — Phố Đêm Bến Cảng*: VS **Hổ Đen** (Băng Bóng Đêm)
  2. *Chương 2 — Ngã Tư Thép Đỏ*: VS **Ám Ảnh Đỏ** → VS **Boss Thiết Quyền**
  3. *Chương 3 — Trạm Y Tế Ngầm*: VS **Bác Sĩ Cuồng Nộ**
  4. *Chương 4 — Đại Lộ Hoàng Hôn*: VS **Trùm Cuối Đại Ca Bóng Tối** (có Phase 2 Cuồng Nộ + Đấu Chưởng!)
- **2. Tập Luyện CV (Training 1v1)**: Máu & Nội lực tự hồi để bạn test thoải mái cả 12 động tác webcam trước khi đấu hoặc thuyết trình.
- **3. Đối Kháng 2 Người Tại Máy (Local PvP 1v1)**: P1 dùng Webcam CV hoặc `A/D + J/K/U/I/L/O/Space/Q/E/C/R`; P2 dùng `←/→ + Numpad 1–9` (hoặc `N, M, ',', '.', B, V, [, ], P`, `↓` cúi né, `/` thủ). *(Hỗ trợ mở rộng Online / 2 Camera sau).*

---

## 4. Hướng Dẫn Chạy Nhanh

### Bước 1: Mở game (Tự động bật Webcam MediaPipe Hands + PiP)
Nhấp đúp **`start_game.bat`** (hoặc mở thư mục `godot_game/` trong Godot 4.7).
- Game tự động bật webcam, chạy **MediaPipe Hands** ở luồng riêng và hiển thị khung hình PiP thu nhỏ (kèm khung xương 21 điểm) ở góc dưới bên trái.
- Có thể dùng **song song cả Bàn phím lẫn Cử chỉ tay** cùng lúc. Nếu máy không có webcam, game tự động chuyển sang chơi bình thường bằng Bàn phím.

### Bước 2: Chạy kiểm thử bộ nhận diện & luồng UDP (tùy chọn)
```powershell
cd quyen_vuong_duong_pho\cv_engine
.venv\Scripts\python.exe test_e2e.py
.venv\Scripts\python.exe realtime_controller.py --demo-replay
```

### Bước 3: Mở cửa sổ debug MediaPipe Hands độc lập (tùy chọn)
Nhấp đúp **`start_cv_hands.bat`** (phím nóng: `[C]` Hiệu chỉnh tâm ngang, `[R]` Reset bộ lọc, `[Q]` Thoát).

---

## 4. Cốt Truyện 4 Chương & Hệ Thống Chiến Đấu
1. **Chương 1 — Phố Đêm Bến Cảng**: Chiến đấu trên phố đêm với Băng Bóng Đêm → **BOSS: Hổ Đen**.
2. **Chương 2 — Ngã Tư Thép Đỏ**: Giao tranh tại ngã tư đèn giao thông với Vệ Sĩ phòng thủ → **BOSS: Thiết Quyền**.
3. **Chương 3 — Trạm Y Tế Ngầm**: Đột nhập phòng thí nghiệm y tế ngầm → **BOSS: Bác Sĩ Cuồng Nộ**.
4. **Chương 4 — Đại Lộ Hoàng Hôn**: Trận quyết chiến cuối cùng → **TRÙM CUỐI: Đại Ca Bóng Tối**.

**Combo đặc biệt**:
- `Jab → Cross → Hook`: **Liên Hoàn Tam Quyền** (`1.45×` sát thương)
- `Jab → Front Kick → Uppercut`: **Phá Thủ Thăng Long** (`1.60×` sát thương)
- `Né (Dodge) → Cross`: **Phản Đòn Chớp Nhoáng** (`1.50×` sát thương)
- `Phản Chấn (Block đúng lúc) → Uppercut`: **Chấn Thiên Phản Kích** (`1.75×` sát thương)
- `Special Wave` (khi đủ 100% Nội Lực): **Tuyệt Kỹ Long Quyền** (Sóng xung kích 3D diện rộng)

Dữ liệu so sánh trải nghiệm chơi bằng **CV vs Bàn phím** (thời gian qua màn, Max Combo, Phản chấn, độ trễ CV trung bình, FPS) được tự động ghi vào `playtest_comparison.csv` trong thư mục dữ liệu người dùng của Godot (`user://playtest_comparison.csv`).
