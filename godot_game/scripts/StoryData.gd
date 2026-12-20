extends RefCounted
class_name StoryData

## Complete 4-Chapter Story & Dialogue Script for Quyền Vương Đường Phố.
## Triggers:
##   - ON_GAME_START
##   - ON_CHAPTER_START (chapter 1..4)
##   - ON_BOSS_SPAWN    (chapter 1..4)
##   - ON_BOSS_DEFEATED (chapter 1..4, incl. Chapter 4 Victory Epilogue)

const ROLE_COLORS := {
	"NARRATOR": Color(0.84, 0.88, 0.96),
	"HERO": Color(0.18, 0.88, 1.0),
	"ALLY": Color(1.0, 0.82, 0.24),
	"BOSS": Color(1.0, 0.24, 0.42),
}


static func _line(chapter: int, trigger: String, speaker: String, role: String, badge: String, text: String) -> Dictionary:
	return {
		"chapter": chapter,
		"trigger": trigger,
		"speaker": speaker,
		"role": role,
		"badge": badge,
		"themeColor": ROLE_COLORS.get(role, Color.WHITE),
		"text": text,
	}


static func get_prologue() -> Array[Dictionary]:
	return [
		_line(0, "ON_GAME_START", "NGƯỜI DẪN CHUYỆN", "NARRATOR", "📜",
			"Đêm xuống trên Tân Cảng, ánh đèn neon che giấu những giao dịch ngầm của Tập Đoàn Bóng Tối..."),
		_line(0, "ON_GAME_START", "NGƯỜI DẪN CHUYỆN", "NARRATOR", "⚡",
			"Chúng đang phát tán huyết thanh biến con người thành những cỗ máy chiến đấu mất trí. Chỉ có nắm đấm và sức mạnh Điện Quang của cậu mới ngăn được thảm họa này!"),
	]


static func get_chapter_start(chapter_id: int) -> Array[Dictionary]:
	match chapter_id:
		1:
			return [
				_line(1, "ON_CHAPTER_START", "NPC: ÔNG BA (GÁC CẢNG)", "ALLY", "👴",
					"Cậu trẻ, đừng tiến sâu vào bến tàu! Băng Bóng Đêm đã phong tỏa toàn bộ khu vực này rồi."),
				_line(1, "ON_CHAPTER_START", "NHÂN VẬT CHÍNH", "HERO", "⚡",
					"Cháu buộc phải qua đây. Tên Hổ Đen đang giữ bản đồ dẫn tới căn cứ của chúng."),
				_line(1, "ON_CHAPTER_START", "NPC: ÔNG BA (GÁC CẢNG)", "ALLY", "👴",
					"Cẩn thận nắm đấm của hắn! Hãy khởi động kỹ thế thủ trước khi xông lên!"),
			]
		2:
			return [
				_line(2, "ON_CHAPTER_START", "NPC: ÔNG BA (BỘ ĐÀM)", "ALLY", "📻",
					"Cậu đã tới Ngã Tư Thép Đỏ rồi sao? Cẩn thận đám Vệ Sĩ giáp sắt, chúng phòng thủ cực kỳ kín kẽ!"),
				_line(2, "ON_CHAPTER_START", "NHÂN VẬT CHÍNH", "HERO", "⚡",
					"Giáp dày đến mấy cũng không chịu nổi cú đá phá thủ và chiêu Điện Quang đâu."),
			]
		3:
			return [
				_line(3, "ON_CHAPTER_START", "NPC: Y TÁ LINH", "ALLY", "🩺",
					"Cứu với! Hắn đang ép tiêm huyết thanh biến dị vào các võ sinh bị bắt cóc!"),
				_line(3, "ON_CHAPTER_START", "NHÂN VẬT CHÍNH", "HERO", "⚡",
					"Cô mau tìm chỗ nấp đi! Tôi sẽ chặn đứng thí nghiệm điên rồ này ngay lập tức!"),
			]
		4:
			return [
				_line(4, "ON_CHAPTER_START", "NGƯỜI DẪN CHUYỆN", "NARRATOR", "🌆",
					"Ánh hoàng hôn nhuộm đỏ cả đại lộ. Phía cuối con đường là kẻ đứng đầu toàn bộ bóng tối của thành phố."),
				_line(4, "ON_CHAPTER_START", "NHÂN VẬT CHÍNH", "HERO", "⚡",
					"Mọi chuyện bắt đầu từ đây, và cũng sẽ kết thúc tại đây!"),
			]
	return []


static func get_boss_spawn(chapter_id: int) -> Array[Dictionary]:
	match chapter_id:
		1:
			return [
				_line(1, "ON_BOSS_SPAWN", "BOSS: HỔ ĐEN", "BOSS", "🐯",
					"Grrr... Lại thêm một con chuột nhắt dám bén mảng tới địa bàn của Băng Bóng Đêm. Ta sẽ nghiền nát xương cốt ngươi!"),
				_line(1, "ON_BOSS_SPAWN", "NHÂN VẬT CHÍNH", "HERO", "⚡",
					"Nói nhiều vô ích. Giao bản đồ ra đây, Hổ Đen!"),
			]
		2:
			return [
				_line(2, "ON_BOSS_SPAWN", "BOSS: THIẾT QUYỀN", "BOSS", "🦾",
					"Đứng lại! Ta là bức tường thép bất khả xâm phạm của Tập Đoàn Bóng Tối. Đôi tay trần của ngươi không thể làm trầy nổi lớp giáp này!"),
				_line(2, "ON_BOSS_SPAWN", "NHÂN VẬT CHÍNH", "HERO", "⚡",
					"Vậy hãy thử đỡ trọn sức mạnh này xem sao!"),
			]
		3:
			return [
				_line(3, "ON_BOSS_SPAWN", "BOSS: BÁC SĨ CUỒNG NỘ", "BOSS", "🧪",
					"Hahahaha! Hoàn hảo! Một mẫu vật sống tràn đầy năng lượng Điện Quang! Để ta tiêm cho ngươi một liều thuốc tiến hóa nhé!"),
				_line(3, "ON_BOSS_SPAWN", "NHÂN VẬT CHÍNH", "HERO", "⚡",
					"Thí nghiệm của ông kết thúc tại đây rồi!"),
			]
		4:
			return [
				_line(4, "ON_BOSS_SPAWN", "TRÙM CUỐI: ĐẠI CA BÓNG TỐI", "BOSS", "👁",
					"Ngươi đã đánh bại toàn bộ thuộc hạ của ta... Đáng khen đấy. Nhưng trước sức mạnh tuyệt đối của Bóng Tối, tia sáng nhỏ nhoi của ngươi sẽ bị nuốt chửng!"),
				_line(4, "ON_BOSS_SPAWN", "NHÂN VẬT CHÍNH", "HERO", "⚡",
					"Ánh sáng sinh ra là để xua tan bóng tối. Chuẩn bị tiếp chiêu đi!"),
			]
	return []


static func get_boss_defeated(chapter_id: int) -> Array[Dictionary]:
	match chapter_id:
		1:
			return [
				_line(1, "ON_BOSS_DEFEATED", "BOSS: HỔ ĐEN", "BOSS", "🐯",
					"Khụ... Không ngờ ngươi lại mạnh đến thế... Nhưng ngươi không bao giờ vượt qua được chốt chặn ở Ngã Tư Thép Đỏ đâu!"),
			]
		2:
			return [
				_line(2, "ON_BOSS_DEFEATED", "BOSS: THIẾT QUYỀN", "BOSS", "🦾",
					"Cái gì?! Găng tay hợp kim của ta... nứt vỡ rồi sao?! Lối xuống Trạm Y Tế Ngầm ở ngay sau lưng ta... nhưng gã Bác Sĩ đó điên thật sự đấy!"),
			]
		3:
			return [
				_line(3, "ON_BOSS_DEFEATED", "BOSS: BÁC SĨ CUỒNG NỘ", "BOSS", "🧪",
					"Không thể nào... Công trình cả đời của ta... Đại Ca Bóng Tối đang đợi ngươi trên Đại Lộ Hoàng Hôn... Hắn sẽ kết liễu ngươi!"),
			]
		4:
			return [
				_line(4, "ON_BOSS_DEFEATED", "TRÙM CUỐI: ĐẠI CA BÓNG TỐI", "BOSS", "👁",
					"Không... Bóng tối... đang tan biến..."),
				_line(4, "ON_BOSS_DEFEATED", "NPC: ÔNG BA & Y TÁ LINH", "ALLY", "🎉",
					"Cậu làm được rồi! Thành phố Tân Cảng đã thực sự được giải phóng!"),
				_line(4, "ON_BOSS_DEFEATED", "NGƯỜI DẪN CHUYỆN", "NARRATOR", "🌅",
					"Bình minh mới lại ló rạng trên bến cảng. Huyền thoại về võ sư Điện Quang sẽ còn được nhắc mãi..."),
			]
	return []
