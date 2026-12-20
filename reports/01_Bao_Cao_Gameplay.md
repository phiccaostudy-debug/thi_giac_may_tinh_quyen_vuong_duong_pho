# BÁO CÁO THIẾT KẾ GAMEPLAY & HỆ THỐNG CHIẾN ĐẤU
**Đề tài (Chủ đề 12):** Quyền Vương Đường Phố — Game Hành Động Đối Kháng 3D Ứng Dụng Thị Giác Máy Tính  
**Engine:** Godot 4.7 (Forward+) | **Phong cách:** Street Fighter 2.5D/3D 1v1 Nhịp & Tầm Đánh (Footsies)

---

## 1. Triết Lý Thiết Kế Gameplay

Thay vì xây dựng một game hành động tự do 360° (vốn khó điều khiển hướng đi và xoay camera khi chỉ đứng/ngồi trước webcam laptop), **Quyền Vương Đường Phố** được định hình theo phong cách **Đối kháng 1v1 góc nhìn ngang (2.5D/3D Street Fighter)** trên một làn chiến đấu duy nhất ($z = 0$, $x \in [-7.0, +7.0]$).

Triết lý cốt lõi xoay quanh **3 trụ cột**:
1. **Chơi rảnh tay 100% bằng cử chỉ webcam trực quan**: Chỉ dùng 9 hành động nửa thân (có chế độ toàn thân dự phòng), không cần xoay camera, không có tình huống nhảy ra sau lưng đối thủ (khóa tường đứng chống cross-up).
2. **Chiến đấu theo Nhịp & Tầm đánh (Spacing / Footsies)**: Không thể bấm đấm đá liên tục để thắng; người chơi phải đọc nhịp chuẩn bị của Boss (`1–4 nhịp`), căn khoảng cách tiến/lùi, quản lý **Thể Lực**, phá vỡ **Thanh Stress** của đối thủ và né đòn bằng **Nhảy** hoặc **Duỗi thẳng 2 tay**.
3. **Thế thủ mặc định tự nhiên**: Đứng yên giơ hai nắm đấm song song = tự động phòng thủ; di chuyển/nhảy/ra đòn = tạm mở thủ, tạo sự cân bằng rủi ro – phần thưởng rõ ràng.

---

## 2. Cốt Truyện 4 Chương & Bối Cảnh 3D

Trò chơi gồm **4 chương liên kết** kể về hành trình giải cứu thành phố khỏi liên minh các băng nhóm đường phố, mỗi chương diễn ra trên một sàn đấu 3D rộng $14\text{m}$ (`[-7.0, +7.0]`) với bối cảnh, ánh sáng và Boss đặc trưng riêng:

| Chương | Tên màn chơi | Bối cảnh 3D & Ánh sáng | Boss đại diện | Phần thưởng |
|---:|---|---|---|---:|
| **1** | **Phố Đêm Bến Cảng** | Đường phố đêm (*Modular Roads*), biển hiệu arcade neon, đường chân trời thành phố, đèn đường vàng-xanh | **Boss 1: Ám Ảnh Đỏ** *(Roi Điện)* | `140 SP` |
| **2** | **Ngã Tư Thép Đỏ** | Ngã tư lớn (`Road2_X`), đèn giao thông phát sáng, rào chắn công nghiệp, ánh hoàng hôn đỏ rực | **Boss 2: Bác Sĩ Cuồng Nộ** *(Ném 3 Bom)* | `180 SP` |
| **3** | **Trạm Y Tế Ngầm** | Nội thất phòng thí nghiệm ngầm (*Hospital Assets*), cửa sổ & màn hình phát sáng xanh lục, giường bệnh & máy y tế | **Boss 3: Huyết Độc Sư** *(Debuff Thể Lực)* | `230 SP` |
| **4** | **Đại Lộ Hoàng Hôn** | Đại lộ lớn với cổng neon khổng lồ, ánh tím-vàng kịch tính cho trận quyết chiến cuối cùng | **Boss 4 (Trùm Cuối): Đại Ca Bóng Tối** | `400 SP` |

*(Ngoài ra, nếu người chơi thất bại ở bất kỳ trận Boss nào vẫn nhận được `+40 SP` khích lệ để vào Võ Đường nâng cấp và phục thù).*

---

## 3. Hệ Thống Điều Khiển 9 Cử Chỉ & 8 Phím Đơn Giản

**Thế thủ gốc (`IDLE`)**: Hai tay giơ **song song hướng lên trời** ở dạng nắm đấm trước ngực → **Tự động phòng thủ** khi đứng yên trên mặt đất.

| Hành động | Cử chỉ Webcam (Nửa thân — Mặc định) | Cử chỉ Toàn thân (Dự phòng) | Phím P1 | Phím P2 (PvP) | Vai trò chiến thuật |
|---|---|---|---|---|---|
| **Tiến tới** (`MOVE_FORWARD`) | Đẩy lùi **tay trái** về sau | Đẩy lùi tay trái / bước tới | `D` | `→` | Đi bước nhịp áp sát (**0 Thể lực**) |
| **Lùi lại** (`MOVE_BACK`) | Đẩy ngược **tay phải** về sau | Đẩy ngược tay phải / bước lùi | `A` | `←` | Đi bước nhịp lùi né tầm đánh (**0 Thể lực**) |
| **Nhảy lên** (`JUMP`) | Kéo **cả hai tay** lùi lại cùng lúc | Kéo 2 tay lùi + bật nhảy | `W` | `↑` | Né Roi thấp, Bom, Sóng Độc, Ulti toàn map (`22` Thể lực) |
| **Đấm** (`PUNCH`) | **Tay phải** đấm thẳng | Tay phải đấm thẳng | `J` | `Num1`/`N` | Tầm ngắn nhất (`1.70m`), tự nối combo 3 đòn (`18` Thể lực) |
| **Đá** (`KICK`) | **Tay trái** đấm thẳng | Đá chân phải | `K` | `Num2`/`M` | Tầm trung-dài (`2.65–2.90m`) + **tầm cao Anti-Air** (`24` Thể lực) |
| **Chiêu Điện Quang** (`SPECIAL_BEAM`) | Tạo hình **chữ thập `+` Siêu Nhân Điện Quang** | Tấn rộng + chữ thập `+` | `L` | `Num3`/`P` | **Toàn map (`15m`)**, tốn `50%` EX (`100%` EX = Siêu Tia) |
| **Phản chấn** (`BLOCK`) | Bắt chéo hai tay chữ **X** trước mặt | Chéo tay chữ X | `Space` | `Num0`/`/` | Kích hoạt **Phản Chấn (Parry)** làm choáng địch |
| **Né tầm cao** (`DUCK`) | Từ thế thủ **duỗi thẳng 2 tay** ra trước | Duỗi thẳng 2 tay / ngồi xổm | `S` | `↓` | Cúi né **Roi tầm cao** & **Tia Điện Quang** |

---

## 4. Các Cơ Chế Chiến Đấu Cốt Lõi

### 4.1. Phân Tầng Tầm Đánh & Nhịp Di Chuyển
- **Đấm (`1.70m – 1.88m`)**: Ngắn nhất, tốc độ ra đòn nhanh nhất (`0.30s`), bấm liên tiếp tự nối chuỗi **Đấm thẳng → Móc ngang → Uppercut hất tung** (`Tam Quyền`).
- **Đá (`2.65m – 2.90m`, cao `2.95m – 3.10m`)**: Xa hơn và đánh được tầm cao (Anti-Air) để đánh chặn đối thủ đang nhảy; nếu người chơi đang nhảy sẽ ra **Đá bay trên không (`AIR_KICK`)**.
- **Tia Điện Quang (`Toàn map`)**: Bắn tia plasma 3D xuyên suốt sàn đấu; có thể **đấu chưởng triệt tiêu** tia của Boss. Tuy nhiên nếu Boss đang ở trạng thái **Tỉnh (còn Stress)**, Boss sẽ dựng khiên đỡ được!
- **Nhịp di chuyển có độ khựng nhẹ**: Mỗi bước di chuyển kéo dài `0.19s` kèm `0.095s` khựng nghỉ nhịp giữa các bước, tạo cảm giác bước chân chắc chắn thay vì trượt tự do.
- **Khóa trục không nhảy qua đầu**: Tường chắn dọc vô hình giữa P1 (`x_P1 ≤ x_P2 - 1.25m`) đảm bảo hai võ sĩ không bao giờ nhảy ra sau lưng nhau.

### 4.2. Hệ Thống Thể Lực (Stamina) & Chống Spam
- Người chơi có thanh **Thể Lực** (mặc định `100`, nâng tối đa `200`).
- **Di chuyển tiến/lùi hoàn toàn miễn phí (`0` Thể lực)** để khuyến khích giữ khoảng cách (*footsies*), ngoại trừ khi dính lời nguyền Debuff của Boss 3/4.
- **Đấm (`18`), Đá (`24`), Nhảy (`22`)** tiêu hao Thể Lực và chỉ bắt đầu hồi sau `0.72s` dừng ra đòn → triệt tiêu hoàn toàn lối chơi spam nút.

### 4.3. Hệ Thống Thanh Stress / Thanh Thủ Hai Chiều
Mỗi nhân vật (cả người chơi lẫn từng Boss) đều có **Thanh Stress** với dung lượng riêng biệt:
- **Trạng thái TỈNH (`Stress > 0`)**: Vừa có thể tấn công, vừa có thể phòng thủ (Boss tỉnh tự động đỡ được Tia Điện Quang toàn map).
- **Trạng thái VỠ STRESS (`Stress = 0`, duy trì `6.5s`)**:
  - **Với Boss/Quái**: Boss **vẫn tiếp tục tấn công bình thường nhưng KHÔNG THỂ PHÒNG THỦ** (nhận `+20%` sát thương và ăn trọn Tia Điện Quang toàn map!).
  - **Với Người Chơi**: Người chơi lập tức bị **CHOÁNG (`2.2s`, có thể giảm qua nâng cấp)** và rơi vào trạng thái Vỡ Thủ cho đến khi hồi phục.

### 4.4. Hệ Thống Nhịp Chuẩn Bị (1–4 Nhịp) & Placeholder 3D Trên Đầu Boss
Để người chơi đọc được ý đồ của Boss một cách công bằng mà không làm rối màn hình bằng chữ:
- **Tầm đánh càng dài → Cộng thêm nhịp chuẩn bị (`0.36s`/nhịp, tối đa 4 nhịp)**:
  - `1 nhịp (●)`: Cận chiến tầm ngắn (`≤ 2.4m`).
  - `2 nhịp (● ●)`: Tầm trung (`2.4 – 3.5m`).
  - `3 nhịp (● ● ●)`: Tầm dài (`3.5 – 5.2m`: Roi `4.4m`, Ném 3 quả Bom).
  - `4 nhịp (● ● ● ●)`: Chiêu toàn map (`> 5.2m`: Sóng Độc Debuff, Tia Hắc Điện Quang).
- **Placeholder 3D (`Label3D`) nổi ngay trên đầu Boss**: Hiển thị biểu tượng hành động màu sắc trực quan (`⬇ ROI THẤP (NHẢY)`, `⬆ ROI CAO (CÚI)`, `💣×3 VÀO BẠN`, `💣×3 CHẶN TRƯỚC`, `☠ SÓNG ĐỘC`, `⚡ ĐIỆN QUANG`) kèm chấm nhịp sáng dần (`● ○ ○` → `● ● ●`).
- **Cơ chế Lừa (Feint — "Tưởng đánh mà không đánh")**: Boss dùng cùng placeholder và tư thế chuẩn bị nhưng bất ngờ hủy chiêu kèm chớp tím ở nhịp cuối để đánh lừa người chơi ra đòn hoặc nhảy sớm.

---

## 5. Hồ Sơ 4 Boss Đặc Trưng

| Boss | Thanh Stress | Máu (HP) | Bộ kỹ năng đặc trưng | Cách khắc chế chính |
|---|---:|---:|---|---|
| **1. Ám Ảnh Đỏ** *(Ch.1)* | `105` | `215` | **Roi Điện tầm dài (`4.4m`, 3 nhịp)**: Roi quét thấp dưới đất (Cam) & Roi quất tầm cao (Xanh) + Đòn giả (30%) | Đếm 3 nhịp: Cam thì **Nhảy**, Xanh thì **Duỗi thẳng 2 tay (`DUCK`)**, áp sát phản công |
| **2. Bác Sĩ Cuồng Nộ** *(Ch.2)* | `120` | `245` | **Lùi giữ khoảng cách (`5.6m`)**, luân phiên ném **3 quả Bom ngay vị trí người chơi** và **3 quả Bom dàn hàng trước mặt** + **Ulti Toàn Map 5 nhịp** | Nhìn placeholder `💣×3 VÀO BẠN` vs `CHẶN TRƯỚC` để tiến/lùi/nhảy qua vùng nổ |
| **3. Huyết Độc Sư** *(Ch.3)* | `155` | `275` | **Sóng Độc Toàn Map (4 nhịp)** gây **Debuff 7 giây: di chuyển cũng mất `10` Thể Lực/bước** và giảm tốc độ hồi Thể Lực + Lao đánh tầm trung + **Ulti 5 nhịp** | Đếm 4 nhịp nhảy né Sóng Độc; nếu dính độc phải tiết kiệm từng bước đi & nâng nhánh Thể Lực / Nội Lực Lv.3 |
| **4. Đại Ca Bóng Tối** *(Ch.4 — Trùm Cuối)* | `195` | `350` | Tổng hợp toàn bộ: Roi Hắc Ám `4.55m` thấp/cao, Mưa 3 Bom, Hắc Điện Quang, **Phase 2 Cuồng Nộ (`≤ 55%` HP)** có thêm Sóng Độc + **Ulti Toàn Map 5 nhịp** | Giữ vững nhịp thở, phá Stress `195` rồi dồn combo + Tia Điện Quang; **hủy Ulti 5 nhịp** để phản sát thương lớn |

**Cơ chế Ulti Toàn Map 5 Nhịp của Boss**:
- Boss thực hiện chuỗi 5 nhịp đánh (hiển thị bằng 5 chấm gọn gàng: `○ / ◆ / 🔥`), trong đó **chỉ ngẫu nhiên 1 trong 4 nhịp đầu là nhịp Đánh Thật (`🔥` chớp Đỏ)**, các nhịp còn lại là nhịp giả.
- Nếu người chơi **giữ vững thế thủ đúng nhịp Đánh Thật**: **hủy ngay Ulti toàn map + phản sát thương lớn + phá `58` Stress & làm choáng Boss `1.55s`!**
- Nếu bị lừa bỏ thủ hoặc mất thanh thủ, Boss xả sóng chấn động toàn sàn đấu (chỉ có thể **Nhảy cao đúng lúc** để né).

---

## 6. Hệ Thống Võ Đường Nâng Cấp & 3 Chế Độ Chơi

### Võ Đường Nâng Cấp 6 Nhánh (Lưu tự động `user://quyen_vuong_save.json`)
Có thể truy cập từ **Menu chính**, **sau mỗi trận thắng Boss** và **ngay trên màn hình Thất bại**:
1. **Sức Mạnh Quyền Cước (Lv.0–5)**: `+14%` sát thương & `+10%` sát thương Stress/cấp.
2. **Thể Lực Bền Bỉ (Lv.0–5)**: `+20` Thể Lực tối đa & `+18%` tốc độ hồi Thể Lực/cấp.
3. **Tinh Thần Thép (Lv.0–5)**: `+20` Thanh Thủ tối đa & `-0.25s` thời gian Choáng khi vỡ thủ/cấp.
4. **Sinh Lực Võ Sĩ (Lv.0–5)**: `+25` Máu tối đa/cấp.
5. **Phản Xạ Siêu Phàm (Lv.0–5)**: Mở rộng khung Phản Chấn & `+5%` tỉ lệ Chí mạng/cấp.
6. **Nội Lực Điện Quang (Lv.0–5)**: `+20%` tốc độ tích EX/cấp; **Lv.3 mở khóa Kháng Độc (`-35%` thời gian Debuff)**; **Lv.5 mở khóa Siêu Điện Quang Xuyên Thủ** (100% EX xuyên thủ cả khi Boss còn Tỉnh!).

### 3 Chế Độ Chơi
1. **Arcade Cốt Truyện 1v1 (4 Chương – 4 Boss – BO3)**: Thể thức thắng 2/3 hiệp, đồng hồ 99 giây, lưu tiến trình nâng cấp.
2. **Tập Luyện CV (Training 1v1)**: Máu, Thể Lực và EX tự hồi để kiểm tra thoải mái 9 động tác webcam trước khi đấu hoặc thuyết trình.
3. **Đối Kháng 2 Người Tại Máy (Local PvP 1v1)**: P1 điều khiển bằng Webcam CV hoặc bàn phím trái; P2 điều khiển bằng bàn phím phải (kiến trúc mở sẵn để nâng cấp Online / 2 Camera ở giai đoạn sau).
