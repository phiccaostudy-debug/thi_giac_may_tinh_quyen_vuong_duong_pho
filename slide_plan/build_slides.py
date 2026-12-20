"""Build both the PowerPoint (.pptx) and HTML5 mirror deck from slide_plan/readme.md."""

from __future__ import annotations

import html
import os
from pathlib import Path
from PIL import Image
from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.util import Inches, Pt

ROOT = Path(__file__).resolve().parent
IMAGES_DIR = ROOT / "images"
PPTX_OUT = ROOT / "Quyen_Vuong_Duong_Pho_Presentation.pptx"
HTML_OUT = ROOT / "Quyen_Vuong_Duong_Pho_Slides.html"

# 16:9 widescreen (13.333" x 7.5" == 1280px x 720px at 96 DPI)
SLIDE_W_IN = 13.333333
SLIDE_H_IN = 7.5

# Theme Palette (Dark Cyberpunk Arcade matching UIDesignTokens.gd)
C_BG = RGBColor(0x07, 0x0B, 0x14)
C_CARD = RGBColor(0x0E, 0x17, 0x2A)
C_CARD_ALT = RGBColor(0x13, 0x1F, 0x38)
C_BORDER = RGBColor(0x26, 0x35, 0x54)
C_TEXT = RGBColor(0xF1, 0xF5, 0xF9)
C_MUTED = RGBColor(0x94, 0xA3, 0xB8)
C_SUB = RGBColor(0xCB, 0xD5, 0xE1)

C_GOLD = RGBColor(0xFB, 0xBF, 0x24)
C_CYAN = RGBColor(0x22, 0xD3, 0xEE)
C_RED = RGBColor(0xF4, 0x3F, 0x5E)
C_EMERALD = RGBColor(0x10, 0xB9, 0x81)
C_VIOLET = RGBColor(0xA8, 0x55, 0xF7)
C_WHITE = RGBColor(0xFF, 0xFF, 0xFF)
C_DARK_TEXT = RGBColor(0x0F, 0x17, 0x2A)

FONT_MAIN = "Segoe UI"
FONT_MONO = "Consolas"


def rgb_hex(c: RGBColor) -> str:
    return f"#{c[0]:02x}{c[1]:02x}{c[2]:02x}"


def set_bg(slide, color: RGBColor = C_BG) -> None:
    bg = slide.background
    fill = bg.fill
    fill.solid()
    fill.fore_color.rgb = color


def add_rect(
    slide,
    x: float,
    y: float,
    w: float,
    h: float,
    fill_color: RGBColor,
    border_color: RGBColor | None = None,
    border_pt: float = 1.0,
    rounded: bool = False,
):
    shape_type = MSO_SHAPE.ROUNDED_RECTANGLE if rounded else MSO_SHAPE.RECTANGLE
    shp = slide.shapes.add_shape(shape_type, Inches(x), Inches(y), Inches(w), Inches(h))
    if rounded:
        try:
            shp.adjustments[0] = 0.04
        except Exception:
            pass
    shp.fill.solid()
    shp.fill.fore_color.rgb = fill_color
    if border_color is not None:
        shp.line.color.rgb = border_color
        shp.line.width = Pt(border_pt)
    else:
        shp.line.fill.background()
    shp.shadow.inherit = False
    return shp


def add_textbox(
    slide,
    x: float,
    y: float,
    w: float,
    h: float,
    text: str = "",
    font_size: float = 12,
    color: RGBColor = C_TEXT,
    bold: bool = False,
    italic: bool = False,
    font_name: str = FONT_MAIN,
    align=PP_ALIGN.LEFT,
    valign=MSO_ANCHOR.TOP,
    margin_lr: float = 0.04,
    margin_tb: float = 0.02,
):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = valign
    tf.margin_left = Inches(margin_lr)
    tf.margin_right = Inches(margin_lr)
    tf.margin_top = Inches(margin_tb)
    tf.margin_bottom = Inches(margin_tb)
    if text:
        p = tf.paragraphs[0]
        p.alignment = align
        r = p.add_run()
        r.text = text
        r.font.name = font_name
        r.font.size = Pt(font_size)
        r.font.bold = bold
        r.font.italic = italic
        r.font.color.rgb = color
    return tb


def add_rich_runs(p, segments: list[tuple[str, bool, RGBColor, str | None]], font_size: float) -> None:
    """segments: list of (text, bold, color, optional_font_name)"""
    for seg_text, seg_bold, seg_color, seg_font in segments:
        r = p.add_run()
        r.text = seg_text
        r.font.name = seg_font or FONT_MAIN
        r.font.size = Pt(font_size)
        r.font.bold = seg_bold
        r.font.color.rgb = seg_color


def add_bullets(
    slide,
    x: float,
    y: float,
    w: float,
    h: float,
    bullets: list[list[tuple[str, bool, RGBColor, str | None]]],
    font_size: float = 11.5,
    space_after: float = 5,
    line_spacing: float = 1.15,
):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = Inches(0.04)
    tf.margin_right = Inches(0.04)
    tf.margin_top = Inches(0.02)
    tf.margin_bottom = Inches(0.02)
    for idx, segs in enumerate(bullets):
        p = tf.paragraphs[0] if idx == 0 else tf.add_paragraph()
        p.space_after = Pt(space_after)
        p.line_spacing = line_spacing
        add_rich_runs(p, segs, font_size)
    return tb


def add_header_footer(
    slide,
    badge: str,
    title: str,
    slide_num: int,
    accent: RGBColor = C_CYAN,
) -> None:
    set_bg(slide, C_BG)
    # Top accent bar
    add_rect(slide, 0.0, 0.0, SLIDE_W_IN, 0.05, accent)

    # Section badge pill
    badge_w = max(2.2, min(4.2, len(badge) * 0.088 + 0.35))
    pill = add_rect(slide, 0.50, 0.18, badge_w, 0.27, C_CARD_ALT, accent, 1.0, rounded=True)
    tf = pill.text_frame
    tf.word_wrap = False
    tf.margin_left = Inches(0.06)
    tf.margin_right = Inches(0.06)
    tf.margin_top = Inches(0.01)
    tf.margin_bottom = Inches(0.01)
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    p = tf.paragraphs[0]
    p.alignment = PP_ALIGN.CENTER
    r = p.add_run()
    r.text = badge
    r.font.name = FONT_MAIN
    r.font.size = Pt(9.5)
    r.font.bold = True
    r.font.color.rgb = accent

    # Slide title
    add_textbox(
        slide,
        0.50,
        0.48,
        12.33,
        0.44,
        title,
        font_size=21,
        color=C_TEXT,
        bold=True,
        margin_lr=0.0,
        margin_tb=0.0,
    )
    # Thin divider line
    add_rect(slide, 0.50, 0.96, 12.33, 0.018, C_BORDER)
    add_rect(slide, 0.50, 0.96, 2.20, 0.022, accent)

    # Footer
    add_rect(slide, 0.50, 7.12, 12.33, 0.012, C_BORDER)
    add_textbox(
        slide,
        0.50,
        7.16,
        9.50,
        0.24,
        "QUYỀN VƯƠNG ĐƯỜNG PHỐ  •  ĐỒ ÁN THỊ GIÁC MÁY TÍNH (CHỦ ĐỀ 12)",
        font_size=9.5,
        color=C_MUTED,
        bold=False,
        margin_lr=0.0,
    )
    add_textbox(
        slide,
        11.20,
        7.16,
        1.63,
        0.24,
        f"SLIDE {slide_num} / 8",
        font_size=9.5,
        color=accent,
        bold=True,
        align=PP_ALIGN.RIGHT,
        margin_lr=0.0,
    )


def add_card_frame(
    slide,
    x: float,
    y: float,
    w: float,
    h: float,
    title: str,
    accent: RGBColor,
    title_size: float = 13.0,
) -> float:
    """Draws a styled card with top accent strip and returns content start y."""
    add_rect(slide, x, y, w, h, C_CARD, C_BORDER, 1.0, rounded=True)
    add_rect(slide, x + 0.14, y + 0.10, 0.06, 0.25, accent)
    add_textbox(
        slide,
        x + 0.26,
        y + 0.08,
        w - 0.38,
        0.30,
        title,
        font_size=title_size,
        color=accent,
        bold=True,
        margin_lr=0.0,
        margin_tb=0.0,
        valign=MSO_ANCHOR.MIDDLE,
    )
    return y + 0.42


def fit_image_dims(img_path: Path, max_w: float, max_h: float) -> tuple[float, float]:
    with Image.open(img_path) as im:
        iw, ih = im.size
    ratio = iw / ih
    w = max_w
    h = w / ratio
    if h > max_h:
        h = max_h
        w = h * ratio
    return w, h


def add_image_panel(
    slide,
    x: float,
    y: float,
    box_w: float,
    box_h: float,
    img_name: str,
    caption: str | None = None,
    border_color: RGBColor = C_CYAN,
    white_bg: bool = False,
):
    img_path = IMAGES_DIR / img_name
    cap_h = 0.28 if caption else 0.0
    pad = 0.06
    avail_w = box_w - 2 * pad
    avail_h = box_h - cap_h - 2 * pad
    iw, ih = fit_image_dims(img_path, avail_w, avail_h)

    frame_fill = C_WHITE if white_bg else C_CARD
    add_rect(slide, x, y, box_w, box_h, frame_fill, border_color, 1.25, rounded=True)

    ix = x + (box_w - iw) / 2.0
    iy = y + pad + (avail_h - ih) / 2.0
    slide.shapes.add_picture(str(img_path), Inches(ix), Inches(iy), Inches(iw), Inches(ih))

    if caption:
        cap_bg = C_CARD_ALT
        add_rect(slide, x + 0.02, y + box_h - cap_h, box_w - 0.04, cap_h - 0.02, cap_bg)
        add_textbox(
            slide,
            x + 0.08,
            y + box_h - cap_h + 0.01,
            box_w - 0.16,
            cap_h - 0.03,
            caption,
            font_size=9.5,
            color=C_SUB,
            bold=False,
            italic=True,
            align=PP_ALIGN.CENTER,
            valign=MSO_ANCHOR.MIDDLE,
            margin_lr=0.0,
            margin_tb=0.0,
        )


def set_notes(slide, notes_text: str) -> None:
    notes_slide = slide.notes_slide
    tf = notes_slide.notes_text_frame
    tf.text = notes_text


def style_cell(
    cell,
    text: str,
    font_size: float = 10.0,
    color: RGBColor = C_TEXT,
    bg_color: RGBColor = C_CARD,
    bold: bool = False,
    font_name: str = FONT_MAIN,
    align=PP_ALIGN.LEFT,
):
    cell.fill.solid()
    cell.fill.fore_color.rgb = bg_color
    cell.vertical_anchor = MSO_ANCHOR.MIDDLE
    cell.margin_left = Inches(0.08)
    cell.margin_right = Inches(0.08)
    cell.margin_top = Inches(0.03)
    cell.margin_bottom = Inches(0.03)
    tf = cell.text_frame
    tf.word_wrap = True
    p = tf.paragraphs[0]
    p.alignment = align
    r = p.add_run()
    r.text = text
    r.font.name = font_name
    r.font.size = Pt(font_size)
    r.font.bold = bold
    r.font.color.rgb = color


SPEAKER_NOTES = {
    1: (
        "Xin chào thầy/cô và các bạn. Hôm nay nhóm xin trình bày đồ án Quyền Vương Đường Phố (Chủ đề 12) "
        "— tựa game đối kháng 3D góc nhìn 2.5D trên Godot 4.7, cho phép người chơi tung đòn đấm, đá, phòng thủ, "
        "né đòn và bắn tia năng lượng trực tiếp bằng cử chỉ bàn tay qua webcam theo thời gian thực."
    ),
    2: (
        "Để việc điều khiển qua webcam nhạy và không mỏi tay, nhóm chọn góc nhìn ngang 2.5D giúp người chơi "
        "chỉ cần giữ các tư thế tay gọn nhẹ trước camera laptop. Trò chơi dẫn dắt người chơi qua cốt truyện 4 chương "
        "giải cứu thành phố Tân Cảng khỏi âm mưu huyết thanh biến dị của Tập Đoàn Bóng Tối."
    ),
    3: (
        "Mỗi chương sở hữu bối cảnh và Boss với chiến thuật riêng: từ roi điện tầm dài ở Chương 1, "
        "mưa 3 quả bom ở Chương 2, lời nguyền hút thể lực khi bước đi ở Chương 3, "
        "cho tới Trùm Cuối ở Chương 4 kết hợp toàn bộ kỹ năng cùng Phase 2 Cuồng Nộ."
    ),
    4: (
        "Người chơi điều khiển nhân vật qua 9 tư thế bàn tay trực quan như chữ V để đá, chữ X để phòng thủ "
        "và dấu cộng để bắn Tia Điện Quang, chỉ cần giữ khoảng 140ms. Game cung cấp đầy đủ chế độ Cốt truyện, "
        "Tập luyện CV và Đối kháng 2 người trên cùng máy."
    ),
    5: (
        "Về chiến đấu, người chơi phải giữ khoảng cách hợp lý để phá vỡ thanh Stress trong 6.5 giây trước khi xả sát thương, "
        "đồng thời đọc nhịp chuẩn bị 1–4 nhịp và canh phản chấn đúng nhịp đỏ thật trong chiêu Ulti 5 nhịp của Boss. "
        "Điểm SP sau mỗi trận dùng để mở khóa cây kỹ năng 10 nút tại Võ đường."
    ),
    6: (
        "Hệ thống tách riêng tiến trình Python CV và Godot 4.7 qua 3 cổng UDP để camera ~30 FPS không làm tụt khung hình 60 FPS của game, "
        "đồng thời kết hợp tín hiệu phím và camera bằng logic OR với cơ chế Anti-IDLE Overwrite. "
        "Phía CV trích xuất 21 điểm khớp bàn tay bất biến tỷ lệ và lọc nhiễu qua PoseHoldTimer."
    ),
    7: (
        "Ở hướng nghiên cứu học sâu chuỗi thời gian 24 frame trên 33 khớp, mô hình TCN đạt độ bền vững cao nhất "
        "tới 97.74% Macro-F1 toàn thân và bộ hậu xử lý triệt tiêu hoàn toàn tỷ lệ kích hoạt nhầm về 0.00%. "
        "Song song đó, phía Godot 4.7 xây dựng hoạt ảnh 65 xương, 4 đấu trường theo seed cùng hệ thống shader phản chiếu neon và âm thanh thích ứng."
    ),
    8: (
        "Dự án được kiểm chứng đồng bộ bằng các bài test tự động từ Python đến Godot chạy trọn 4 chương với 0 lỗi rò rỉ bộ nhớ, "
        "đồng thời tự động ghi CSV so sánh giữa điều khiển webcam và bàn phím. Trong tương lai, nhóm hướng tới lượng tử hóa ONNX "
        "và mở rộng chế độ PvP hai người cùng dùng camera hoặc đấu qua mạng. Xin cảm ơn thầy/cô và các bạn đã lắng nghe!"
    ),
}


def build_pptx() -> None:
    prs = Presentation()
    prs.slide_width = Inches(SLIDE_W_IN)
    prs.slide_height = Inches(SLIDE_H_IN)
    blank = prs.slide_layouts[6]

    # =========================================================================
    # SLIDE 1 — TRANG BÌA (TITLE SLIDE)
    # =========================================================================
    s1 = prs.slides.add_slide(blank)
    set_bg(s1, C_BG)
    add_rect(s1, 0.0, 0.0, SLIDE_W_IN, 0.07, C_GOLD)
    add_rect(s1, 0.0, 7.43, SLIDE_W_IN, 0.07, C_CYAN)

    # Left hero text column
    pill1 = add_rect(s1, 0.55, 0.55, 4.35, 0.34, C_CARD_ALT, C_CYAN, 1.1, rounded=True)
    tf = pill1.text_frame
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    p = tf.paragraphs[0]
    p.alignment = PP_ALIGN.CENTER
    r = p.add_run()
    r.text = "ĐỒ ÁN THỊ GIÁC MÁY TÍNH  •  CHỦ ĐỀ 12"
    r.font.name = FONT_MAIN
    r.font.size = Pt(10.5)
    r.font.bold = True
    r.font.color.rgb = C_CYAN

    add_textbox(
        s1, 0.55, 1.05, 5.50, 1.25,
        "QUYỀN VƯƠNG\nĐƯỜNG PHỐ",
        font_size=38, color=C_GOLD, bold=True, margin_lr=0.0, margin_tb=0.0,
    )
    add_textbox(
        s1, 0.55, 2.38, 5.45, 0.72,
        "Game Hành Động Đối Kháng 3D Ứng Dụng Thị Giác Máy Tính",
        font_size=15.5, color=C_TEXT, bold=True, margin_lr=0.0, margin_tb=0.0,
    )
    add_rect(s1, 0.55, 3.16, 2.50, 0.035, C_RED)

    # 3 info cards
    info_cards = [
        ("Môn học & Chế độ điều khiển", "Thị Giác Máy Tính  •  Song song Cử chỉ Bàn tay qua Webcam (CV) & Bàn phím", C_GOLD),
        ("Engine & Đồ họa 3D", "Godot 4.7 (Forward+ / GDScript 2.0)  •  Hoạt ảnh 65 xương & Shader Neon", C_CYAN),
        ("Công nghệ AI & Truyền thông", "Python • MediaPipe Hands (21 điểm) & PoseLandmarker (33 khớp)\nPyTorch (BiLSTM-Attn, TCN, Temporal Transformer) • UDP Bridge", C_EMERALD),
    ]
    cy = 3.38
    for lbl, val, acc in info_cards:
        add_rect(s1, 0.55, cy, 5.35, 0.88, C_CARD, C_BORDER, 1.0, rounded=True)
        add_rect(s1, 0.55, cy, 0.08, 0.88, acc)
        add_textbox(s1, 0.75, cy + 0.08, 5.05, 0.24, lbl, font_size=10.5, color=acc, bold=True, margin_lr=0.0, margin_tb=0.0)
        add_textbox(s1, 0.75, cy + 0.34, 5.05, 0.48, val, font_size=10.5, color=C_SUB, bold=False, margin_lr=0.0, margin_tb=0.0)
        cy += 0.98

    # Right hero screenshot
    add_image_panel(
        s1, 6.15, 0.95, 6.68, 4.18,
        "slide_01_man_hinh_chinh_title.png",
        "Màn hình Title Screen 3D Phố Đêm Bến Cảng — Chọn võ sĩ & 3 chế độ chơi",
        border_color=C_GOLD,
    )

    # Roadmap strip at bottom
    add_rect(s1, 6.15, 5.28, 6.68, 1.02, C_CARD_ALT, C_BORDER, 1.0, rounded=True)
    add_textbox(s1, 6.32, 5.36, 6.35, 0.24, "CẤU TRÚC TRÌNH BÀY (8 SLIDE • ~8–10 PHÚT)", font_size=10.0, color=C_CYAN, bold=True, margin_lr=0.0, margin_tb=0.0)
    add_bullets(
        s1, 6.32, 5.62, 6.35, 0.62,
        [
            [("(1) ", True, C_GOLD, None), ("Tổng quan & Cốt truyện 4 Chương (1–3)   ", False, C_SUB, None),
             ("(2) ", True, C_RED, None), ("Điều khiển CV, Chiến đấu & Boss AI (4–5)", False, C_SUB, None)],
            [("(3) ", True, C_CYAN, None), ("Kỹ thuật CV & Game 3D Godot 4.7 (6–7)   ", False, C_SUB, None),
             ("(4) ", True, C_EMERALD, None), ("Kiểm chứng & Tổng kết (8)", False, C_SUB, None)],
        ],
        font_size=10.0, space_after=2,
    )

    add_textbox(s1, 0.55, 6.82, 12.23, 0.28, "Tài nguyên ảnh minh họa trực tiếp từ bản dựng Godot 4.7 & pipeline Python cv_engine", font_size=9.5, color=C_MUTED, italic=True, margin_lr=0.0)
    set_notes(s1, SPEAKER_NOTES[1])

    # =========================================================================
    # SLIDE 2 — ĐẶT VẤN ĐỀ, MỤC TIÊU & BỐI CẢNH CỐT TRUYỆN
    # =========================================================================
    s2 = prs.slides.add_slide(blank)
    add_header_footer(
        s2,
        "PHẦN 1  •  TỔNG QUAN & CỐT TRUYỆN",
        "Bài Toán Điều Khiển Webcam & Bối Cảnh Giải Cứu Tân Cảng",
        2,
        accent=C_CYAN,
    )

    # Left column: 2 cards
    y_c1 = add_card_frame(s2, 0.50, 1.12, 6.35, 3.12, "Đặt Vấn Đề & Mục Tiêu (CV × Game 3D)", C_CYAN, 13.0)
    add_bullets(
        s2, 0.66, y_c1, 6.05, 2.55,
        [
            [("• Bài toán điều khiển: ", True, C_GOLD, None),
             ("Camera tự do 360° qua webcam khó kiểm soát & dễ mỏi tay trước laptop → chọn lối chơi ", False, C_TEXT, None),
             ("2.5D Street Fighter", True, C_CYAN, None),
             (" trên 1 làn (", False, C_TEXT, None),
             ("x ∈ [-7.0, +7.0], z = 0", False, C_SUB, FONT_MONO),
             (").", False, C_TEXT, None)],
            [("• Thị giác máy tính: ", True, C_GOLD, None),
             ("Nhận dạng ", False, C_TEXT, None),
             ("9 hành động", True, C_CYAN, None),
             (" real-time qua ", False, C_TEXT, None),
             ("MediaPipe Hands 21 điểm", True, C_TEXT, None),
             (" (giữ tư thế tĩnh ", False, C_TEXT, None),
             ("~140ms", True, C_EMERALD, FONT_MONO),
             (") & nghiên cứu chuỗi thời gian ", False, C_TEXT, None),
             ("PoseLandmarker 33 khớp (BiLSTM-Attn, TCN, Transformer)", False, C_SUB, None),
             (".", False, C_TEXT, None)],
            [("• Game 3D Godot 4.7: ", True, C_GOLD, None),
             ("Hoàn chỉnh chiến dịch ", False, C_TEXT, None),
             ("4 chương", True, C_TEXT, None),
             (", 4 Boss cơ chế riêng, Võ đường 10 nút & hệ thống ghi log thực nghiệm CV vs Bàn phím.", False, C_TEXT, None)],
        ],
        font_size=11.2, space_after=6,
    )

    y_c2 = add_card_frame(s2, 0.50, 4.38, 6.35, 2.58, "Cốt Truyện Mở Đầu (StoryData.gd + DialoguePopup.gd)", C_GOLD, 13.0)
    add_bullets(
        s2, 0.66, y_c2, 6.05, 2.05,
        [
            [("• Bối cảnh: ", True, C_GOLD, None),
             ("Tập Đoàn Bóng Tối", True, C_RED, None),
             (" phát tán ", False, C_TEXT, None),
             ("huyết thanh biến dị", True, C_TEXT, None),
             (" gây rối loạn tại thành phố ", False, C_TEXT, None),
             ("Tân Cảng", True, C_CYAN, None),
             (".", False, C_TEXT, None)],
            [("• Tuyến nhân vật: ", True, C_GOLD, None),
             ("Võ sư trẻ mang sức mạnh ", False, C_TEXT, None),
             ("Điện Quang", True, C_CYAN, None),
             (" cùng ", False, C_TEXT, None),
             ("Ông Ba (Gác Cảng)", True, C_TEXT, None),
             (" & ", False, C_TEXT, None),
             ("Y Tá Linh", True, C_TEXT, None),
             (" tiến công qua 4 địa bàn.", False, C_TEXT, None)],
            [("• Hội thoại tự động 4 mốc: ", True, C_GOLD, None),
             ("ON_GAME_START • ON_CHAPTER_START • ON_BOSS_SPAWN • ON_BOSS_DEFEATED", False, C_SUB, FONT_MONO)],
        ],
        font_size=11.2, space_after=6,
    )

    # Right column: 2 stacked images
    add_image_panel(
        s2, 7.05, 1.12, 5.78, 2.84,
        "slide_02a_menu_chon_nhan_vat_pvp.png",
        "Menu chọn đấu sĩ P1/P2 (Punk, Cyber Agent, SWAT, Mech) & 3 chế độ chơi",
        border_color=C_CYAN,
    )
    add_image_panel(
        s2, 7.05, 4.12, 5.78, 2.84,
        "slide_03a_cot_truyen_mo_dau.png",
        "Hộp thoại mở đầu cốt truyện trên nền Tân Cảng về đêm",
        border_color=C_GOLD,
    )
    set_notes(s2, SPEAKER_NOTES[2])

    # =========================================================================
    # SLIDE 3 — CHIẾN DỊCH 4 CHƯƠNG & 4 BOSS CƠ CHẾ RIÊNG
    # =========================================================================
    s3 = prs.slides.add_slide(blank)
    add_header_footer(
        s3,
        "PHẦN 1  •  CHIẾN DỊCH 4 CHƯƠNG",
        "Hành Trình 4 Chương: Từ Bến Cảng Đêm Đến Đại Lộ Hoàng Hôn",
        3,
        accent=C_GOLD,
    )

    chapters = [
        (
            0.50, 1.12, C_GOLD,
            "CHƯƠNG 1 • PHỐ ĐÊM BẾN CẢNG",
            "harbor_night",
            "Boss 1: Ám Ảnh Đỏ",
            "HP 360  •  Stress 105  •  Thưởng 140 SP",
            [
                [("• Vũ khí: ", True, C_GOLD, None), ("Sát thủ ", False, C_TEXT, None), ("Roi Điện tầm 4.4m", True, C_CYAN, None), (".", False, C_TEXT, None)],
                [("• Khắc chế: ", True, C_GOLD, None), ("Roi thấp cam → ", False, C_TEXT, None), ("Nhảy", True, C_EMERALD, None), ("; Roi cao xanh → ", False, C_TEXT, None), ("Cúi né", True, C_EMERALD, None), (".", False, C_TEXT, None)],
                [("• Tuyệt kỹ: ", True, C_GOLD, None), ("Ulti 5 nhịp cảnh báo đỏ/tím.", False, C_SUB, None)],
            ],
            "slide_04a_chuong_1_boss_am_anh_do.png",
        ),
        (
            6.78, 1.12, C_EMERALD,
            "CHƯƠNG 2 • NGÃ TƯ THÉP ĐỎ",
            "industrial_crossroads",
            "Boss 2: Bác Sĩ Cuồng Nộ",
            "HP 420  •  Stress 120  •  Thưởng 180 SP",
            [
                [("• Chiến thuật: ", True, C_EMERALD, None), ("Chủ động ", False, C_TEXT, None), ("lùi giữ tầm 5.4m", True, C_CYAN, None), (".", False, C_TEXT, None)],
                [("• Mưa Bom: ", True, C_EMERALD, None), ("Luân phiên ném ", False, C_TEXT, None), ("3 bom vị trí P1", True, C_GOLD, None), (" & ", False, C_TEXT, None), ("3 bom chặn trước mặt", True, C_GOLD, None), (".", False, C_TEXT, None)],
                [("• Tuyệt kỹ: ", True, C_EMERALD, None), ("Kèm Ulti toàn sàn 5 nhịp.", False, C_SUB, None)],
            ],
            "slide_04b_chuong_2_boss_bac_si_cuong_no.png",
        ),
        (
            0.50, 4.12, C_VIOLET,
            "CHƯƠNG 3 • TRẠM Y TẾ NGẦM",
            "underground_clinic",
            "Boss 3: Huyết Độc Sư",
            "HP 480  •  Stress 155  •  Thưởng 230 SP",
            [
                [("• Cơ chế đặc trưng: ", True, C_VIOLET, None), ("Tung ", False, C_TEXT, None), ("Sóng Độc Toàn Map", True, C_VIOLET, None), (".", False, C_TEXT, None)],
                [("• Debuff: ", True, C_VIOLET, None), ("Ngay cả ", False, C_TEXT, None), ("di chuyển cũng tiêu hao Thể Lực", True, C_RED, None), (", ép người chơi kiểm soát nhịp.", False, C_TEXT, None)],
                [("• Khắc chế: ", True, C_VIOLET, None), ("Node Võ đường Kháng Độc -45%.", False, C_SUB, None)],
            ],
            "slide_05a_chuong_3_boss_huyet_doc_su.png",
        ),
        (
            6.78, 4.12, C_RED,
            "CHƯƠNG 4 • ĐẠI LỘ HOÀNG HÔN",
            "grand_boulevard",
            "Trùm Cuối: Đại Ca Bóng Tối",
            "Stress 195  •  Thưởng 400 SP",
            [
                [("• Hội tụ kỹ năng: ", True, C_RED, None), ("Roi Hắc Ám thấp/cao + ", False, C_TEXT, None), ("Mưa 3 Bom", True, C_GOLD, None), (".", False, C_TEXT, None)],
                [("• Đột biến: ", True, C_RED, None), ("Phase 2 Cuồng Nộ", True, C_RED, None), (" tăng áp lực dồn dập.", False, C_TEXT, None)],
                [("• Đỉnh điểm: ", True, C_RED, None), ("Ulti Toàn Map 5 Nhịp", True, C_CYAN, None), (" đòi hỏi phản chấn chuẩn.", False, C_TEXT, None)],
            ],
            "slide_05b_chuong_4_trum_cuoi_dai_ca_bong_toi.png",
        ),
    ]

    for cx, cy, acc, ch_title, map_id, boss_name, stats, buls, img_name in chapters:
        cw, ch = 6.05, 2.84
        add_rect(s3, cx, cy, cw, ch, C_CARD, acc, 1.15, rounded=True)
        add_rect(s3, cx, cy, cw, 0.36, C_CARD_ALT)
        add_textbox(s3, cx + 0.12, cy + 0.04, 3.60, 0.28, ch_title, font_size=11.0, color=acc, bold=True, margin_lr=0.0, valign=MSO_ANCHOR.MIDDLE)
        add_textbox(s3, cx + 3.70, cy + 0.04, 2.22, 0.28, map_id, font_size=9.5, color=C_MUTED, font_name=FONT_MONO, align=PP_ALIGN.RIGHT, margin_lr=0.0, valign=MSO_ANCHOR.MIDDLE)

        # Left text info inside card
        add_textbox(s3, cx + 0.14, cy + 0.44, 2.68, 0.30, boss_name, font_size=13.0, color=C_TEXT, bold=True, margin_lr=0.0)
        add_textbox(s3, cx + 0.14, cy + 0.75, 2.68, 0.24, stats, font_size=9.5, color=acc, bold=True, margin_lr=0.0)
        add_bullets(s3, cx + 0.10, cy + 1.04, 2.72, 1.72, buls, font_size=10.3, space_after=4, line_spacing=1.12)

        # Right screenshot inside card
        add_image_panel(s3, cx + 2.86, cy + 0.56, 3.06, 1.98, img_name, caption=None, border_color=C_BORDER)

    set_notes(s3, SPEAKER_NOTES[3])

    # =========================================================================
    # SLIDE 4 — ĐIỀU KHIỂN 9 TƯ THẾ TAY (CV) & 3 CHẾ ĐỘ CHƠI
    # =========================================================================
    s4 = prs.slides.add_slide(blank)
    add_header_footer(
        s4,
        "PHẦN 2  •  ĐIỀU KHIỂN & CHẾ ĐỘ CHƠI",
        "Điều Khiển Không Cần Phím — 9 Tư Thế Tay Tĩnh & Trải Nghiệm Đa Chế Độ",
        4,
        accent=C_CYAN,
    )

    # Left top: 9 gestures table
    y_tbl = add_card_frame(s4, 0.50, 1.12, 6.80, 3.88, "9 Tư Thế Tay Cố Định (config.py — Giữ ~140ms)", C_CYAN, 12.5)
    rows_data = [
        ("Hành động", "Phím", "Tư thế bàn tay trước Webcam"),
        ("IDLE", "—", "2 tay nắm đấm"),
        ("MOVE_FORWARD", "D", "Nắm phải + xòe / chỉ trái"),
        ("MOVE_BACK", "A", "Nắm trái + xòe / chỉ phải"),
        ("JUMP", "W", "2 tay xòe hướng lên"),
        ("DUCK", "S", "2 tay xòe hướng xuống"),
        ("PUNCH", "J", "Nắm phải giơ cao / trỏ phải"),
        ("KICK", "K", "Tay trái chữ V (2 ngón)"),
        ("SPECIAL_BEAM", "L", "2 tay giao dấu +"),
        ("BLOCK", "Space", "Bắt chéo cổ tay chữ X"),
    ]
    tbl_shape = s4.shapes.add_table(len(rows_data), 3, Inches(0.64), Inches(y_tbl), Inches(6.52), Inches(3.32))
    tbl = tbl_shape.table
    tbl.columns[0].width = Inches(1.85)
    tbl.columns[1].width = Inches(0.82)
    tbl.columns[2].width = Inches(3.85)

    for r_idx, (act, key, pose) in enumerate(rows_data):
        is_hdr = r_idx == 0
        bg_c = C_CARD_ALT if is_hdr else (C_BG if r_idx % 2 == 1 else C_CARD)
        style_cell(tbl.cell(r_idx, 0), act, font_size=9.8 if not is_hdr else 10.0, color=C_CYAN if not is_hdr else C_GOLD, bg_color=bg_c, bold=True, font_name=FONT_MONO if not is_hdr else FONT_MAIN)
        style_cell(tbl.cell(r_idx, 1), key, font_size=9.8, color=C_GOLD if not is_hdr else C_GOLD, bg_color=bg_c, bold=True, font_name=FONT_MONO if not is_hdr else FONT_MAIN, align=PP_ALIGN.CENTER)
        style_cell(tbl.cell(r_idx, 2), pose, font_size=9.8, color=C_TEXT if not is_hdr else C_GOLD, bg_color=bg_c, bold=is_hdr)

    # Left bottom: 3 game modes card
    y_m = add_card_frame(s4, 0.50, 5.12, 6.80, 1.84, "3 Chế Độ Chơi Hoàn Chỉnh", C_EMERALD, 12.5)
    add_bullets(
        s4, 0.66, y_m, 6.50, 1.32,
        [
            [("• Arcade Cốt Truyện (BO3): ", True, C_GOLD, None), ("Chiến dịch 4 chương, 4 Boss cơ chế riêng & lưu SP Võ đường.", False, C_TEXT, None)],
            [("• Tập Luyện CV (Training): ", True, C_EMERALD, None), ("Làm quen 9 cử chỉ tay tự do cùng Hình Nộm (EX/HP vô hạn).", False, C_TEXT, None)],
            [("• Đối Kháng 2 Người (Local PvP): ", True, C_RED, None), ("P1 dùng Webcam CV / phím trái, P2 dùng phím phải; phân biệt trang phục ", False, C_TEXT, None), ("HERO_OUTFIT vs P2_PVP_OUTFIT", False, C_CYAN, FONT_MONO), (".", False, C_TEXT, None)],
        ],
        font_size=10.5, space_after=4,
    )

    # Right column: 1 large top + 2 bottom side-by-side screenshots
    add_image_panel(
        s4, 7.50, 1.12, 5.33, 3.26,
        "slide_06a_bang_cu_chi_9_dong_tac.png",
        "Bảng hướng dẫn 9 cử chỉ tay & phím tắt ngay trong game [H]",
        border_color=C_CYAN,
    )
    add_image_panel(
        s4, 7.50, 4.52, 2.58, 2.44,
        "slide_06b_che_do_tap_luyen_training.png",
        "Chế độ Tập Luyện CV",
        border_color=C_EMERALD,
    )
    add_image_panel(
        s4, 10.25, 4.52, 2.58, 2.44,
        "slide_10a_doi_khang_2_nguoi_local_pvp.png",
        "Đấu Local PvP 1v1",
        border_color=C_RED,
    )
    set_notes(s4, SPEAKER_NOTES[4])

    # =========================================================================
    # SLIDE 5 — CƠ CHẾ CHIẾN ĐẤU, BOSS AI & VÕ ĐƯỜNG NÂNG CẤP
    # =========================================================================
    s5 = prs.slides.add_slide(blank)
    add_header_footer(
        s5,
        "PHẦN 2  •  CHIẾN ĐẤU, BOSS AI & VÕ ĐƯỜNG",
        "Chiến Thuật Footsies, Boss AI 9 Trạng Thái & Cây Kỹ Năng 10 Nút",
        5,
        accent=C_RED,
    )

    # Top row: 3 cards
    y_t1 = add_card_frame(s5, 0.50, 1.12, 3.98, 3.30, "Phân Tầng Tầm Đánh & Stress", C_GOLD, 12.2)
    add_bullets(
        s5, 0.62, y_t1, 3.74, 2.80,
        [
            [("• Đấm (1.70–1.88m): ", True, C_GOLD, None), ("Combo Jab → Hook → Uppercut (", False, C_TEXT, None), ("18 TL", True, C_CYAN, None), (").", False, C_TEXT, None)],
            [("• Đá (2.65–2.90m): ", True, C_GOLD, None), ("Tầm dài + ", False, C_TEXT, None), ("Anti-Air (2.95–3.10m, 24 TL)", True, C_CYAN, None), (".", False, C_TEXT, None)],
            [("• Tia Điện Quang (15m): ", True, C_GOLD, None), ("Tiêu hao EX, đấu chưởng toàn map.", False, C_TEXT, None)],
            [("• Thể Lực & Stress: ", True, C_GOLD, None), ("Di chuyển ", False, C_TEXT, None), ("0 TL", True, C_EMERALD, None), (" (trừ Debuff); phá cạn Stress làm Boss ", False, C_TEXT, None), ("Vỡ Stress 6.5s", True, C_RED, None), (" (mất thủ).", False, C_TEXT, None)],
        ],
        font_size=10.4, space_after=5, line_spacing=1.13,
    )

    y_t2 = add_card_frame(s5, 4.68, 1.12, 3.98, 3.30, "Boss AI (EnemyAI.gd — 9 Trạng Thái)", C_RED, 12.2)
    add_bullets(
        s5, 4.80, y_t2, 3.74, 2.80,
        [
            [("• FSM 9 trạng thái: ", True, C_RED, None), ("FOOTSIES, APPROACH, RETREAT, BLOCKING, WINDUP, FEINT_PAUSE, RECOVER, ULTI_CHARGE, ULTI_BEAT", False, C_SUB, FONT_MONO), (".", False, C_TEXT, None)],
            [("• Nhịp chuẩn bị: ", True, C_RED, None), ("Báo ", False, C_TEXT, None), ("1–4 nhịp (0.52s/nhịp)", True, C_GOLD, None), (" qua ", False, C_TEXT, None), ("Label3D", False, C_CYAN, FONT_MONO), (" + ", False, C_TEXT, None), ("Đòn Giả (Feint)", True, C_VIOLET, None), (" chớp tím.", False, C_TEXT, None)],
            [("• Ulti 5 nhịp (1.05s/nhịp): ", True, C_RED, None), ("Thủ (BLOCK) đúng 1 nhịp Đỏ thật để hủy Ulti & phản sát thương lớn.", False, C_TEXT, None)],
        ],
        font_size=10.3, space_after=5, line_spacing=1.13,
    )

    y_t3 = add_card_frame(s5, 8.86, 1.12, 3.97, 3.30, "Võ Đường 10 Nút (SkillTreeCanvas.gd)", C_EMERALD, 12.2)
    add_bullets(
        s5, 8.98, y_t3, 3.73, 2.80,
        [
            [("• Tiến trình lưu tự động: ", True, C_EMERALD, None), ("user://quyen_vuong_save.json", False, C_SUB, FONT_MONO), (" bằng ", False, C_TEXT, None), ("SP", True, C_GOLD, None), (" (thua vẫn nhận +40 SP).", False, C_TEXT, None)],
            [("• Cấu trúc: ", True, C_EMERALD, None), ("1 nút gốc + 3 nhánh × 3 tầng:", False, C_TEXT, None)],
            [("  - Công: ", True, C_RED, None), ("Long Quyền Đỉnh (+sát thương & hồi HP).", False, C_TEXT, None)],
            [("  - Thủ: ", True, C_EMERALD, None), ("Phản Chấn Tối Thượng (+cửa sổ & phá Ulti).", False, C_TEXT, None)],
            [("  - Khí: ", True, C_CYAN, None), ("Kháng Độc -45%, Siêu Điện Quang Xuyên Thủ.", False, C_TEXT, None)],
        ],
        font_size=10.3, space_after=4, line_spacing=1.13,
    )

    # Bottom row: 4 screenshots gallery
    gallery_5 = [
        ("slide_07b_cu_da_tam_xa_va_vo_stress.png", "Đá tầm xa & Vỡ Stress 6.5s", C_GOLD),
        ("slide_08b_boss_ulti_5_nhip_phan_chan.png", "Boss Ulti 5 nhịp & Phản chấn", C_RED),
        ("slide_09a_tuyet_ky_tia_dien_quang.png", "Tuyệt kỹ Tia Điện Quang (+)", C_CYAN),
        ("slide_09b_vo_duong_cay_ky_nang_10_nut.png", "Võ đường 10 nút 3 nhánh", C_EMERALD),
    ]
    gx = 0.50
    for img_n, cap, bcol in gallery_5:
        add_image_panel(s5, gx, 4.58, 2.95, 2.38, img_n, cap, border_color=bcol)
        gx += 3.125

    set_notes(s5, SPEAKER_NOTES[5])

    # =========================================================================
    # SLIDE 6 — KIẾN TRÚC KỸ THUẬT & PIPELINE MEDIAPIPE HANDS 21 ĐIỂM
    # =========================================================================
    s6 = prs.slides.add_slide(blank)
    add_header_footer(
        s6,
        "PHẦN 3  •  KIẾN TRÚC KỸ THUẬT & CV PIPELINE",
        "Kiến Trúc Tách Tiến Trình (UDP Bridge) & Nhận Dạng Bàn Tay Thời Gian Thực",
        6,
        accent=C_CYAN,
    )

    # Top flow diagram (4 steps + arrows)
    flow_boxes = [
        ("1. Webcam (~30 FPS)", "ThreadedCamera\nKhung hình liên tục", C_CYAN),
        ("2. MediaPipe Hands", "hand_landmarker.task\nTối đa 2 tay × 21 khớp", C_GOLD),
        ("3. Phân Loại & Lọc", "Hình học bất biến\nPoseHoldTimer (140–160ms)", C_EMERALD),
        ("4. UDP → Godot 4.7", "5055 JSON | 5056 PiP | 5057 Cmd\nUnifiedInput (OR) @ 60 FPS", C_VIOLET),
    ]
    fx = 0.50
    for idx, (ftitle, fsub, facc) in enumerate(flow_boxes):
        fw = 2.86
        add_rect(s6, fx, 1.10, fw, 0.96, C_CARD_ALT, facc, 1.2, rounded=True)
        add_textbox(s6, fx + 0.10, 1.15, fw - 0.20, 0.26, ftitle, font_size=11.0, color=facc, bold=True, align=PP_ALIGN.CENTER, margin_lr=0.0)
        add_textbox(s6, fx + 0.10, 1.43, fw - 0.20, 0.56, fsub, font_size=9.5, color=C_SUB, align=PP_ALIGN.CENTER, margin_lr=0.0)
        if idx < 3:
            add_textbox(s6, fx + fw + 0.01, 1.38, 0.28, 0.36, "➜", font_size=16, color=C_GOLD, bold=True, align=PP_ALIGN.CENTER, margin_lr=0.0)
        fx += fw + 0.30

    # Left column: 2 stacked cards
    y_k1 = add_card_frame(s6, 0.50, 2.20, 6.40, 2.30, "Kiến Trúc Tách Tiến Trình Python CV ↔ Godot 4.7", C_CYAN, 12.2)
    add_bullets(
        s6, 0.64, y_k1, 6.12, 1.82,
        [
            [("• Khởi chạy & Dự phòng: ", True, C_CYAN, None), ("Godot tự chạy Python ẩn (", False, C_TEXT, None), ("--embedded", False, C_SUB, FONT_MONO), ("), tự fallback sang bàn phím nếu thiếu webcam.", False, C_TEXT, None)],
            [("• 3 Cổng UDP nội bộ: ", True, C_CYAN, None), ("5055", True, C_GOLD, FONT_MONO), (" (JSON hành động, trễ ", False, C_TEXT, None), ("< 1 ms", True, C_EMERALD, None), ("), ", False, C_TEXT, None), ("5056", True, C_GOLD, FONT_MONO), (" (JPEG 240×180 + skeleton lên khung ", False, C_TEXT, None), ("PiP", True, C_TEXT, None), ("), ", False, C_TEXT, None), ("5057", True, C_GOLD, FONT_MONO), (" (lệnh ngược RESET, QUIT).", False, C_TEXT, None)],
            [("• UnifiedInputManager.gd: ", True, C_CYAN, None), ("Logic ", False, C_TEXT, None), ("OR", True, C_GOLD, None), (" song song Bàn phím + Camera, ", False, C_TEXT, None), ("Anti-IDLE Overwrite", True, C_TEXT, None), (" & chống dội dùng chung.", False, C_TEXT, None)],
        ],
        font_size=10.4, space_after=4, line_spacing=1.13,
    )

    y_k2 = add_card_frame(s6, 0.50, 4.64, 6.40, 2.32, "Pipeline cv_engine (HandExtractor + Classifier + PoseHoldTimer)", C_GOLD, 12.2)
    add_bullets(
        s6, 0.64, y_k2, 6.12, 1.84,
        [
            [("• Trích xuất 21 điểm khớp: ", True, C_GOLD, None), ("Luồng ", False, C_TEXT, None), ("ThreadedCamera", False, C_SUB, FONT_MONO), (" đọc webcam độc lập, giải mã tối đa 2 tay × 21 khớp.", False, C_TEXT, None)],
            [("• Phân loại hình học bất biến: ", True, C_GOLD, None), ("Chuẩn hóa theo tỷ lệ khoảng cách tới cổ tay (", False, C_TEXT, None), ("WRIST = 0", False, C_SUB, FONT_MONO), ("), trục bàn tay (", False, C_TEXT, None), ("WRIST → MIDDLE_MCP", False, C_SUB, FONT_MONO), (") & tương quan 2 tay (", False, C_TEXT, None), ("+, X", True, C_CYAN, FONT_MONO), (").", False, C_TEXT, None)],
            [("• PoseHoldTimer: ", True, C_GOLD, None), ("Đòn xung giữ ", False, C_TEXT, None), ("140–160ms", True, C_EMERALD, FONT_MONO), (" + cooldown; tư thế duy trì phản hồi nhanh ", False, C_TEXT, None), ("60–80ms", True, C_CYAN, FONT_MONO), (".", False, C_TEXT, None)],
        ],
        font_size=10.4, space_after=4, line_spacing=1.13,
    )

    # Right column: 2 stacked images
    add_image_panel(
        s6, 7.10, 2.20, 5.73, 2.30,
        "slide_11_giao_dien_hud_va_khung_cv.png",
        "Giao diện HUD đầy đủ kèm khung PiP Webcam góc trái dưới",
        border_color=C_CYAN,
    )
    add_image_panel(
        s6, 7.10, 4.64, 5.73, 2.32,
        "slide_12_cv_khung_xuong_21_diem_demo.png",
        "Khung xương 21 điểm MediaPipe Hands & thanh Hold Progress",
        border_color=C_GOLD,
    )
    set_notes(s6, SPEAKER_NOTES[6])

    # =========================================================================
    # SLIDE 7 — HỌC SÂU CHUỖI THỜI GIAN & ĐỒ HỌA 3D GODOT 4.7
    # =========================================================================
    s7 = prs.slides.add_slide(blank)
    add_header_footer(
        s7,
        "PHẦN 3  •  TEMPORAL DL & ĐỒ HỌA 3D GODOT 4.7",
        "Nghiên Cứu Temporal Action Recognition & Kiến Trúc Game 3D Godot 4.7",
        7,
        accent=C_VIOLET,
    )

    # Left top: DL card + table
    y_dl = add_card_frame(s7, 0.50, 1.12, 6.20, 3.60, "Học Sâu Chuỗi Thời Gian (T = 24 frame, 33 khớp Pose)", C_CYAN, 12.2)
    add_bullets(
        s7, 0.64, y_dl, 5.92, 1.12,
        [
            [("• Đặc trưng: ", True, C_CYAN, None), ("Tọa độ chuẩn hóa + vận tốc ΔPₜ + gia tốc Δ²Pₜ + góc cơ sinh học (", False, C_TEXT, None), ("155d", True, C_GOLD, FONT_MONO), (" nửa thân / ", False, C_TEXT, None), ("243d", True, C_GOLD, FONT_MONO), (" toàn thân).", False, C_TEXT, None)],
            [("• Stress-test: ", True, C_CYAN, None), ("Nhiễu σ ∈ [0.022, 0.048], lệch pha ±6 frame, che khuất khớp:", False, C_TEXT, None)],
        ],
        font_size=10.2, space_after=3, line_spacing=1.12,
    )

    dl_rows = [
        ("Kiến trúc", "Nửa thân F1", "Toàn thân F1", "Tham số / Latency", "FTR Sau Lọc"),
        ("TCN (Dilated Conv1D)", "93.68%", "97.74%", "616K • 3.21–4.38 ms", "0.00%"),
        ("Temporal Transformer", "90.98%", "87.72%", "328K • 1.01 ms (~989 FPS)", "0.00%"),
        ("BiLSTM-Attention", "90.78%", "88.83%", "781K • 1.44 ms", "0.00%"),
    ]
    dl_tbl_shp = s7.shapes.add_table(4, 5, Inches(0.64), Inches(2.44), Inches(5.92), Inches(1.48))
    dtbl = dl_tbl_shp.table
    dtbl.columns[0].width = Inches(1.75)
    dtbl.columns[1].width = Inches(0.95)
    dtbl.columns[2].width = Inches(0.95)
    dtbl.columns[3].width = Inches(1.47)
    dtbl.columns[4].width = Inches(0.80)
    for r_idx, row in enumerate(dl_rows):
        is_hdr = r_idx == 0
        bg_c = C_CARD_ALT if is_hdr else (C_BG if r_idx % 2 == 1 else C_CARD)
        for c_idx, val in enumerate(row):
            col = C_GOLD if is_hdr else (C_CYAN if r_idx == 1 and c_idx in (0, 1, 2) else (C_EMERALD if c_idx == 4 else C_TEXT))
            style_cell(dtbl.cell(r_idx, c_idx), val, font_size=9.2, color=col, bg_color=bg_c, bold=(is_hdr or r_idx == 1 or c_idx == 4), align=PP_ALIGN.LEFT if c_idx in (0, 3) else PP_ALIGN.CENTER)

    add_bullets(
        s7, 0.64, 4.02, 5.92, 0.64,
        [
            [("• Hậu xử lý (EMA + Motion Energy Gate + Hysteresis + Cooldown): ", True, C_EMERALD, None),
             ("Giảm ", False, C_TEXT, None), ("FTR", True, C_TEXT, None), (" trên 400 cửa sổ nhiễu từ 11.50%–21.00% xuống ", False, C_TEXT, None),
             ("0.00%", True, C_EMERALD, FONT_MONO), (".", False, C_TEXT, None)],
        ],
        font_size=10.1, space_after=2, line_spacing=1.12,
    )

    # Left bottom: Godot 3D card
    y_gd = add_card_frame(s7, 0.50, 4.86, 6.20, 2.10, "Đồ Họa & Âm Thanh 3D Godot 4.7 Forward+", C_VIOLET, 12.2)
    add_bullets(
        s7, 0.64, y_gd, 5.92, 1.60,
        [
            [("• Hoạt ảnh 65 xương (FighterAnimator.gd + OutfitBuilder.gd): ", True, C_VIOLET, None),
             ("Nội suy slerp cho 19 trạng thái + trang phục gắn xương BoneAttachment3D.", False, C_TEXT, None)],
            [("• Sân đấu 4 chủ đề (ArenaBuilder.gd): ", True, C_VIOLET, None),
             ("Sinh theo THEME_SEEDS, khán giả NPC, mặt đường ướt phản chiếu (wet_cyber_asphalt.gdshader), rào hologram (arena_boundary_barrier.gdshader), thanh năng lượng (ui_energy_bar.gdshader) & SoundManager crossfade BGM thích ứng.", False, C_TEXT, None)],
        ],
        font_size=10.2, space_after=4, line_spacing=1.13,
    )

    # Right column: 3 visuals
    add_image_panel(
        s7, 6.88, 1.12, 5.95, 2.26,
        "slide_13a_bieu_do_so_sanh_mo_hinh.png",
        "So sánh BiLSTM-Attn, TCN & Transformer (Accuracy, Latency & Anti-FTR)",
        border_color=C_CYAN,
        white_bg=True,
    )
    add_image_panel(
        s7, 6.88, 3.52, 2.86, 3.44,
        "slide_13b_ma_tran_nham_lan_tcn.png",
        "Ma trận nhầm lẫn TCN (9 hành động)",
        border_color=C_EMERALD,
        white_bg=True,
    )
    add_image_panel(
        s7, 9.88, 3.52, 2.95, 2.18,
        "slide_14b_san_dau_3d_va_shader_neon.png",
        "Sân đấu 3D & Shader phản chiếu neon",
        border_color=C_VIOLET,
    )
    # Summary KPI chip under 14b
    add_rect(s7, 9.88, 5.82, 2.95, 1.14, C_CARD_ALT, C_GOLD, 1.0, rounded=True)
    add_textbox(s7, 10.02, 5.90, 2.67, 0.24, "ĐIỂM NHẤN KỸ THUẬT", font_size=10.0, color=C_GOLD, bold=True, margin_lr=0.0)
    add_bullets(
        s7, 10.00, 6.16, 2.70, 0.76,
        [
            [("• TCN: ", True, C_CYAN, None), ("97.74% F1 (Full-body)", False, C_TEXT, None)],
            [("• Transformer: ", True, C_CYAN, None), ("1.01 ms CPU", False, C_TEXT, None)],
            [("• Post-filter: ", True, C_EMERALD, None), ("0.00% False Trigger", False, C_TEXT, None)],
        ],
        font_size=9.5, space_after=1, line_spacing=1.1,
    )

    set_notes(s7, SPEAKER_NOTES[7])

    # =========================================================================
    # SLIDE 8 — KIỂM THỬ TỰ ĐỘNG, TELEMETRY & TỔNG KẾT
    # =========================================================================
    s8 = prs.slides.add_slide(blank)
    add_header_footer(
        s8,
        "PHẦN 4  •  KIỂM CHỨNG & TỔNG KẾT",
        "Kiểm Chứng Tự Động, Thực Nghiệm CV vs Bàn Phím & Hướng Phát Triển",
        8,
        accent=C_EMERALD,
    )

    # Left top: QA & Telemetry
    y_qa = add_card_frame(s8, 0.50, 1.12, 6.45, 2.78, "Kiểm Thử Tự Động & Thực Nghiệm (TelemetryLogger.gd)", C_EMERALD, 12.5)
    add_bullets(
        s8, 0.66, y_qa, 6.15, 2.25,
        [
            [("• Kiểm tra tĩnh & Shader: ", True, C_EMERALD, None), ("check_godot_project.py", False, C_SUB, FONT_MONO), (" (0 errors, 0 warnings) • ", False, C_TEXT, None), ("compile_shaders.gd", False, C_SUB, FONT_MONO), (" • ", False, C_TEXT, None), ("verify_arenas.gd", False, C_SUB, FONT_MONO), (" (", False, C_TEXT, None), ("48/48", True, C_GOLD, None), (" cấu hình sân đấu).", False, C_TEXT, None)],
            [("• End-to-End 4 chương & CV: ", True, C_EMERALD, None), ("HeadlessSmokeTest.tscn", False, C_SUB, FONT_MONO), (" (trọn 4 chương: ", False, C_TEXT, None), ("0 SCRIPT ERROR, 0 ObjectDB leak", True, C_CYAN, None), (") • ", False, C_TEXT, None), ("test_e2e.py", False, C_SUB, FONT_MONO), (" (", False, C_TEXT, None), ("9/9", True, C_GOLD, None), (" cử chỉ tay & UDP).", False, C_TEXT, None)],
            [("• Log so sánh CV vs Bàn phím: ", True, C_EMERALD, None), ("Tự xuất ", False, C_TEXT, None), ("user://playtest_comparison.csv", False, C_SUB, FONT_MONO), (" ghi chế độ chơi, thời gian qua màn, Max Combo, Phản chấn, độ trễ CV (ms) & FPS.", False, C_TEXT, None)],
        ],
        font_size=10.6, space_after=5, line_spacing=1.15,
    )

    # Left bottom: Conclusion & Future
    y_sum = add_card_frame(s8, 0.50, 4.04, 6.45, 2.92, "Tổng Kết, Hạn Chế & Hướng Phát Triển", C_GOLD, 12.5)
    add_bullets(
        s8, 0.66, y_sum, 6.15, 2.38,
        [
            [("• Đạt được: ", True, C_EMERALD, None), ("Game đối kháng 3D 4 chương hoàn chỉnh điều khiển qua MediaPipe Hands; kiểm chứng ", False, C_TEXT, None), ("TCN đạt 93.68%–97.74% Macro-F1", True, C_CYAN, None), (" & ", False, C_TEXT, None), ("0.00% FTR", True, C_EMERALD, None), (".", False, C_TEXT, None)],
            [("• Hạn chế: ", True, C_RED, None), ("Local PvP mới hỗ trợ 1 webcam (P1) + bàn phím (P2); cần thu thêm dữ liệu thực tế đa ánh sáng qua ", False, C_TEXT, None), ("collect_my_data.bat", False, C_SUB, FONT_MONO), (".", False, C_TEXT, None)],
            [("• Mở rộng: ", True, C_GOLD, None), ("Lượng tử hóa mô hình sang ", False, C_TEXT, None), ("ONNX / TorchScript", True, C_CYAN, None), ("; hỗ trợ ", False, C_TEXT, None), ("Online PvP (ENet/WebSocket)", True, C_CYAN, None), (" hoặc ", False, C_TEXT, None), ("Dual-Camera 2-Player CV", True, C_CYAN, None), (".", False, C_TEXT, None)],
        ],
        font_size=10.6, space_after=6, line_spacing=1.15,
    )

    # Right column: 2 stacked images
    add_image_panel(
        s8, 7.15, 1.12, 5.68, 2.84,
        "slide_15_man_hinh_ket_thuc_thong_ke.png",
        "Màn hình tổng kết thống kê Combo, Phản chấn & độ trễ CV",
        border_color=C_EMERALD,
    )
    add_image_panel(
        s8, 7.15, 4.12, 5.68, 2.84,
        "slide_16_ket_thuc_chien_thang_toan_do.png",
        "Kết thúc chiến dịch Chương 4: Bình minh trên Tân Cảng",
        border_color=C_GOLD,
    )
    set_notes(s8, SPEAKER_NOTES[8])

    prs.save(str(PPTX_OUT))
    print(f"Saved PPTX: {PPTX_OUT}")


def build_html() -> None:
    """Builds a 1:1 visual HTML5 presentation mirror for browser presenting & visual QA."""
    # Exact CSS using project fonts (BeVietnamPro & ChakraPetch)
    slides_html = []

    def esc(s: str) -> str:
        return html.escape(s)

    def slide_wrap(num: int, badge: str, title: str, accent_hex: str, body_html: str) -> str:
        note = esc(SPEAKER_NOTES[num])
        return f"""
<section class="slide" data-slide="{num}" data-note="{note}" style="--accent:{accent_hex};">
  <div class="top-stripe"></div>
  <header class="hdr">
    <div class="badge">{esc(badge)}</div>
    <h1 class="slide-title">{esc(title)}</h1>
    <div class="hdr-line"><span></span></div>
  </header>
  <main class="content">
    {body_html}
  </main>
  <footer class="ftr">
    <span>QUYỀN VƯƠNG ĐƯỜNG PHỐ  •  ĐỒ ÁN THỊ GIÁC MÁY TÍNH (CHỦ ĐỀ 12)</span>
    <span class="ftr-num">SLIDE {num} / 8</span>
  </footer>
</section>"""

    # Slide 1
    s1_html = f"""
<section class="slide slide-cover" data-slide="1" data-note="{esc(SPEAKER_NOTES[1])}" style="--accent:#fbbf24;">
  <div class="top-stripe" style="background:#fbbf24;"></div>
  <div class="cover-grid">
    <div class="cover-left">
      <div class="badge" style="--accent:#22d3ee;">ĐỒ ÁN THỊ GIÁC MÁY TÍNH  •  CHỦ ĐỀ 12</div>
      <div class="cover-title">QUYỀN VƯƠNG<br>ĐƯỜNG PHỐ</div>
      <div class="cover-sub">Game Hành Động Đối Kháng 3D Ứng Dụng Thị Giác Máy Tính</div>
      <div class="cover-rule"></div>
      <div class="info-chip" style="--chip:#fbbf24;">
        <div class="chip-lbl">Môn học &amp; Chế độ điều khiển</div>
        <div class="chip-val">Thị Giác Máy Tính • Song song Cử chỉ Bàn tay qua Webcam (CV) &amp; Bàn phím</div>
      </div>
      <div class="info-chip" style="--chip:#22d3ee;">
        <div class="chip-lbl">Engine &amp; Đồ họa 3D</div>
        <div class="chip-val">Godot 4.7 (Forward+ / GDScript 2.0) • Hoạt ảnh 65 xương &amp; Shader Neon</div>
      </div>
      <div class="info-chip" style="--chip:#10b981;">
        <div class="chip-lbl">Công nghệ AI &amp; Truyền thông</div>
        <div class="chip-val">Python • MediaPipe Hands (21 điểm) &amp; PoseLandmarker (33 khớp)<br>PyTorch (BiLSTM-Attn, TCN, Temporal Transformer) • UDP Bridge</div>
      </div>
      <div class="cover-foot">Tài nguyên ảnh minh họa trực tiếp từ bản dựng Godot 4.7 &amp; pipeline Python cv_engine</div>
    </div>
    <div class="cover-right">
      <div class="img-card" style="--bcol:#fbbf24; height: 402px;">
        <img src="images/slide_01_man_hinh_chinh_title.png" alt="Title screen">
        <div class="img-cap">Màn hình Title Screen 3D Phố Đêm Bến Cảng — Chọn võ sĩ &amp; 3 chế độ chơi</div>
      </div>
      <div class="roadmap-box">
        <div class="rm-title">CẤU TRÚC TRÌNH BÀY (8 SLIDE • ~8–10 PHÚT)</div>
        <div class="rm-grid">
          <div><b style="color:#fbbf24;">(1)</b> Tổng quan &amp; Cốt truyện 4 Chương (1–3)</div>
          <div><b style="color:#f43f5e;">(2)</b> Điều khiển CV, Chiến đấu &amp; Boss AI (4–5)</div>
          <div><b style="color:#22d3ee;">(3)</b> Kỹ thuật CV &amp; Game 3D Godot 4.7 (6–7)</div>
          <div><b style="color:#10b981;">(4)</b> Kiểm chứng &amp; Tổng kết (8)</div>
        </div>
      </div>
    </div>
  </div>
  <div class="bottom-stripe" style="background:#22d3ee;"></div>
</section>"""
    slides_html.append(s1_html)

    # Slide 2
    s2_body = """
<div class="two-col" style="grid-template-columns: 610px 554px;">
  <div class="stack">
    <div class="card" style="--cacc:#22d3ee; flex: 1.18;">
      <div class="card-hdr">Đặt Vấn Đề &amp; Mục Tiêu (CV × Game 3D)</div>
      <ul class="blist">
        <li><b class="gold">Bài toán điều khiển:</b> Camera tự do 360° qua webcam khó kiểm soát &amp; dễ mỏi tay trước laptop → chọn lối chơi <b class="cyan">2.5D Street Fighter</b> trên 1 làn (<code>x ∈ [-7.0, +7.0], z = 0</code>).</li>
        <li><b class="gold">Thị giác máy tính:</b> Nhận dạng <b class="cyan">9 hành động</b> real-time qua <b>MediaPipe Hands 21 điểm</b> (giữ tư thế tĩnh <code class="em">~140ms</code>) &amp; nghiên cứu chuỗi thời gian <b>PoseLandmarker 33 khớp (BiLSTM-Attn, TCN, Transformer)</b>.</li>
        <li><b class="gold">Game 3D Godot 4.7:</b> Hoàn chỉnh chiến dịch <b>4 chương</b>, 4 Boss cơ chế riêng, Võ đường 10 nút &amp; hệ thống ghi log thực nghiệm CV vs Bàn phím.</li>
      </ul>
    </div>
    <div class="card" style="--cacc:#fbbf24; flex: 1;">
      <div class="card-hdr">Cốt Truyện Mở Đầu (StoryData.gd + DialoguePopup.gd)</div>
      <ul class="blist">
        <li><b class="gold">Bối cảnh:</b> <b class="red">Tập Đoàn Bóng Tối</b> phát tán <b>huyết thanh biến dị</b> gây rối loạn tại thành phố <b class="cyan">Tân Cảng</b>.</li>
        <li><b class="gold">Tuyến nhân vật:</b> Võ sư trẻ mang sức mạnh <b class="cyan">Điện Quang</b> cùng <b>Ông Ba (Gác Cảng)</b> &amp; <b>Y Tá Linh</b> tiến công qua 4 địa bàn.</li>
        <li><b class="gold">Hội thoại tự động 4 mốc:</b> <code>ON_GAME_START • ON_CHAPTER_START • ON_BOSS_SPAWN • ON_BOSS_DEFEATED</code></li>
      </ul>
    </div>
  </div>
  <div class="stack">
    <div class="img-card" style="--bcol:#22d3ee; height: 274px;">
      <img src="images/slide_02a_menu_chon_nhan_vat_pvp.png" alt="Menu">
      <div class="img-cap">Menu chọn đấu sĩ P1/P2 (Punk, Cyber Agent, SWAT, Mech) &amp; 3 chế độ chơi</div>
    </div>
    <div class="img-card" style="--bcol:#fbbf24; height: 274px;">
      <img src="images/slide_03a_cot_truyen_mo_dau.png" alt="Story">
      <div class="img-cap">Hộp thoại mở đầu cốt truyện trên nền Tân Cảng về đêm</div>
    </div>
  </div>
</div>"""
    slides_html.append(slide_wrap(2, "PHẦN 1  •  TỔNG QUAN & CỐT TRUYỆN", "Bài Toán Điều Khiển Webcam & Bối Cảnh Giải Cứu Tân Cảng", "#22d3ee", s2_body))

    # Slide 3
    ch_cards = [
        ("#fbbf24", "CHƯƠNG 1 • PHỐ ĐÊM BẾN CẢNG", "harbor_night", "Boss 1: Ám Ảnh Đỏ", "HP 360 • Stress 105 • Thưởng 140 SP",
         "<li><b>Vũ khí:</b> Sát thủ <b class='cyan'>Roi Điện tầm 4.4m</b>.</li><li><b>Khắc chế:</b> Roi thấp cam → <b class='em'>Nhảy</b>; Roi cao xanh → <b class='em'>Cúi né</b>.</li><li><b>Tuyệt kỹ:</b> Ulti 5 nhịp cảnh báo đỏ/tím.</li>",
         "slide_04a_chuong_1_boss_am_anh_do.png"),
        ("#10b981", "CHƯƠNG 2 • NGÃ TƯ THÉP ĐỎ", "industrial_crossroads", "Boss 2: Bác Sĩ Cuồng Nộ", "HP 420 • Stress 120 • Thưởng 180 SP",
         "<li><b>Chiến thuật:</b> Chủ động <b class='cyan'>lùi giữ tầm 5.4m</b>.</li><li><b>Mưa Bom:</b> Luân phiên ném <b class='gold'>3 bom vị trí P1</b> &amp; <b class='gold'>3 bom chặn trước mặt</b>.</li><li><b>Tuyệt kỹ:</b> Kèm Ulti toàn sàn 5 nhịp.</li>",
         "slide_04b_chuong_2_boss_bac_si_cuong_no.png"),
        ("#a855f7", "CHƯƠNG 3 • TRẠM Y TẾ NGẦM", "underground_clinic", "Boss 3: Huyết Độc Sư", "HP 480 • Stress 155 • Thưởng 230 SP",
         "<li><b>Cơ chế đặc trưng:</b> Tung <b class='violet'>Sóng Độc Toàn Map</b>.</li><li><b>Debuff:</b> Ngay cả <b class='red'>di chuyển cũng tiêu hao Thể Lực</b>, ép kiểm soát nhịp.</li><li><b>Khắc chế:</b> Node Võ đường Kháng Độc -45%.</li>",
         "slide_05a_chuong_3_boss_huyet_doc_su.png"),
        ("#f43f5e", "CHƯƠNG 4 • ĐẠI LỘ HOÀNG HÔN", "grand_boulevard", "Trùm Cuối: Đại Ca Bóng Tối", "Stress 195 • Thưởng 400 SP",
         "<li><b>Hội tụ:</b> Roi Hắc Ám thấp/cao + <b class='gold'>Mưa 3 Bom</b>.</li><li><b>Đột biến:</b> <b class='red'>Phase 2 Cuồng Nộ</b> tăng áp lực dồn dập.</li><li><b>Đỉnh điểm:</b> <b class='cyan'>Ulti Toàn Map 5 Nhịp</b> đòi hỏi phản chấn chuẩn.</li>",
         "slide_05b_chuong_4_trum_cuoi_dai_ca_bong_toi.png"),
    ]
    ch_html = '<div class="grid-2x2">' + "".join(
        f"""<div class="ch-card" style="--cacc:{acc};">
          <div class="ch-top"><span>{t}</span><code>{mid}</code></div>
          <div class="ch-body">
            <div class="ch-text">
              <div class="ch-boss">{boss}</div>
              <div class="ch-stats">{st}</div>
              <ul class="blist compact">{lis}</ul>
            </div>
            <div class="ch-img"><img src="images/{img}" alt="{boss}"></div>
          </div>
        </div>"""
        for acc, t, mid, boss, st, lis, img in ch_cards
    ) + "</div>"
    slides_html.append(slide_wrap(3, "PHẦN 1  •  CHIẾN DỊCH 4 CHƯƠNG", "Hành Trình 4 Chương: Từ Bến Cảng Đêm Đến Đại Lộ Hoàng Hôn", "#fbbf24", ch_html))

    # Slide 4
    gest_rows = [
        ("IDLE", "—", "2 tay nắm đấm"),
        ("MOVE_FORWARD", "D", "Nắm phải + xòe / chỉ trái"),
        ("MOVE_BACK", "A", "Nắm trái + xòe / chỉ phải"),
        ("JUMP", "W", "2 tay xòe hướng lên"),
        ("DUCK", "S", "2 tay xòe hướng xuống"),
        ("PUNCH", "J", "Nắm phải giơ cao / trỏ phải"),
        ("KICK", "K", "Tay trái chữ V (2 ngón)"),
        ("SPECIAL_BEAM", "L", "2 tay giao dấu +"),
        ("BLOCK", "Space", "Bắt chéo cổ tay chữ X"),
    ]
    g_tr = "".join(f"<tr><td><code>{a}</code></td><td class='key'>{k}</td><td>{p}</td></tr>" for a, k, p in gest_rows)
    s4_body = f"""
<div class="two-col" style="grid-template-columns: 652px 512px;">
  <div class="stack">
    <div class="card" style="--cacc:#22d3ee; padding-bottom:10px;">
      <div class="card-hdr">9 Tư Thế Tay Cố Định (config.py — Giữ ~140ms)</div>
      <table class="gtable">
        <thead><tr><th>Hành động</th><th>Phím</th><th>Tư thế bàn tay trước Webcam</th></tr></thead>
        <tbody>{g_tr}</tbody>
      </table>
    </div>
    <div class="card" style="--cacc:#10b981; flex:1;">
      <div class="card-hdr">3 Chế Độ Chơi Hoàn Chỉnh</div>
      <ul class="blist compact">
        <li><b class="gold">Arcade Cốt Truyện (BO3):</b> Chiến dịch 4 chương, 4 Boss cơ chế riêng &amp; lưu SP Võ đường.</li>
        <li><b class="em">Tập Luyện CV (Training):</b> Làm quen 9 cử chỉ tay tự do cùng Hình Nộm (EX/HP vô hạn).</li>
        <li><b class="red">Đối Kháng 2 Người (Local PvP):</b> P1 Webcam CV / phím trái, P2 phím phải; phân biệt trang phục <code class="cyan">HERO_OUTFIT vs P2_PVP_OUTFIT</code>.</li>
      </ul>
    </div>
  </div>
  <div class="stack">
    <div class="img-card" style="--bcol:#22d3ee; height: 314px;">
      <img src="images/slide_06a_bang_cu_chi_9_dong_tac.png" alt="9 gestures">
      <div class="img-cap">Bảng hướng dẫn 9 cử chỉ tay &amp; phím tắt ngay trong game [H]</div>
    </div>
    <div class="two-col" style="grid-template-columns: 1fr 1fr; gap:14px;">
      <div class="img-card" style="--bcol:#10b981; height: 234px;">
        <img src="images/slide_06b_che_do_tap_luyen_training.png" alt="Training">
        <div class="img-cap">Chế độ Tập Luyện CV</div>
      </div>
      <div class="img-card" style="--bcol:#f43f5e; height: 234px;">
        <img src="images/slide_10a_doi_khang_2_nguoi_local_pvp.png" alt="Local PvP">
        <div class="img-cap">Đấu Local PvP 1v1</div>
      </div>
    </div>
  </div>
</div>"""
    slides_html.append(slide_wrap(4, "PHẦN 2  •  ĐIỀU KHIỂN & CHẾ ĐỘ CHƠI", "Điều Khiển Không Cần Phím — 9 Tư Thế Tay Tĩnh & Trải Nghiệm Đa Chế Độ", "#22d3ee", s4_body))

    # Slide 5
    s5_body = """
<div class="three-col" style="height:316px;">
  <div class="card" style="--cacc:#fbbf24;">
    <div class="card-hdr">Phân Tầng Tầm Đánh &amp; Stress</div>
    <ul class="blist compact">
      <li><b class="gold">Đấm (1.70–1.88m):</b> Combo Jab → Hook → Uppercut (<b class="cyan">18 TL</b>).</li>
      <li><b class="gold">Đá (2.65–2.90m):</b> Tầm dài + <b class="cyan">Anti-Air (2.95–3.10m, 24 TL)</b>.</li>
      <li><b class="gold">Tia Điện Quang (15m):</b> Tiêu hao EX, đấu chưởng toàn map.</li>
      <li><b class="gold">Thể Lực &amp; Stress:</b> Di chuyển <b class="em">0 TL</b> (trừ Debuff); phá cạn Stress làm Boss <b class="red">Vỡ Stress 6.5s</b> (mất thủ).</li>
    </ul>
  </div>
  <div class="card" style="--cacc:#f43f5e;">
    <div class="card-hdr">Boss AI (EnemyAI.gd — 9 Trạng Thái)</div>
    <ul class="blist compact">
      <li><b class="red">FSM 9 trạng thái:</b> <code>FOOTSIES, APPROACH, RETREAT, BLOCKING, WINDUP, FEINT_PAUSE, RECOVER, ULTI_CHARGE, ULTI_BEAT</code>.</li>
      <li><b class="red">Nhịp chuẩn bị:</b> Báo <b class="gold">1–4 nhịp (0.52s/nhịp)</b> qua <code class="cyan">Label3D</code> + <b class="violet">Đòn Giả (Feint)</b> chớp tím.</li>
      <li><b class="red">Ulti 5 nhịp (1.05s/nhịp):</b> Thủ (<code>BLOCK</code>) đúng 1 nhịp Đỏ thật để hủy Ulti &amp; phản sát thương lớn.</li>
    </ul>
  </div>
  <div class="card" style="--cacc:#10b981;">
    <div class="card-hdr">Võ Đường 10 Nút (SkillTreeCanvas.gd)</div>
    <ul class="blist compact">
      <li><b class="em">Lưu tự động:</b> <code>user://quyen_vuong_save.json</code> bằng <b class="gold">SP</b> (thua vẫn nhận +40 SP).</li>
      <li><b class="em">Cấu trúc:</b> 1 nút gốc + 3 nhánh × 3 tầng:</li>
      <li>&nbsp;&nbsp;<b class="red">• Công:</b> Long Quyền Đỉnh (+sát thương &amp; hồi HP).</li>
      <li>&nbsp;&nbsp;<b class="em">• Thủ:</b> Phản Chấn Tối Thượng (+cửa sổ &amp; phá Ulti).</li>
      <li>&nbsp;&nbsp;<b class="cyan">• Khí:</b> Kháng Độc -45%, Siêu Điện Quang Xuyên Thủ.</li>
    </ul>
  </div>
</div>
<div class="four-col" style="margin-top:14px; height:228px;">
  <div class="img-card" style="--bcol:#fbbf24;"><img src="images/slide_07b_cu_da_tam_xa_va_vo_stress.png"><div class="img-cap">Đá tầm xa &amp; Vỡ Stress 6.5s</div></div>
  <div class="img-card" style="--bcol:#f43f5e;"><img src="images/slide_08b_boss_ulti_5_nhip_phan_chan.png"><div class="img-cap">Boss Ulti 5 nhịp &amp; Phản chấn</div></div>
  <div class="img-card" style="--bcol:#22d3ee;"><img src="images/slide_09a_tuyet_ky_tia_dien_quang.png"><div class="img-cap">Tuyệt kỹ Tia Điện Quang (+)</div></div>
  <div class="img-card" style="--bcol:#10b981;"><img src="images/slide_09b_vo_duong_cay_ky_nang_10_nut.png"><div class="img-cap">Võ đường 10 nút 3 nhánh</div></div>
</div>"""
    slides_html.append(slide_wrap(5, "PHẦN 2  •  CHIẾN ĐẤU, BOSS AI & VÕ ĐƯỜNG", "Chiến Thuật Footsies, Boss AI 9 Trạng Thái & Cây Kỹ Năng 10 Nút", "#f43f5e", s5_body))

    # Slide 6
    s6_body = """
<div class="flow-row">
  <div class="fbox" style="--facc:#22d3ee;"><div class="ft">1. Webcam (~30 FPS)</div><div class="fs">ThreadedCamera<br>Khung hình liên tục</div></div>
  <div class="farr">➜</div>
  <div class="fbox" style="--facc:#fbbf24;"><div class="ft">2. MediaPipe Hands</div><div class="fs">hand_landmarker.task<br>Tối đa 2 tay × 21 khớp</div></div>
  <div class="farr">➜</div>
  <div class="fbox" style="--facc:#10b981;"><div class="ft">3. Phân Loại &amp; Lọc</div><div class="fs">Hình học bất biến<br>PoseHoldTimer (140–160ms)</div></div>
  <div class="farr">➜</div>
  <div class="fbox" style="--facc:#a855f7;"><div class="ft">4. UDP → Godot 4.7</div><div class="fs">5055 JSON | 5056 PiP | 5057 Cmd<br>UnifiedInput (OR) @ 60 FPS</div></div>
</div>
<div class="two-col" style="grid-template-columns: 614px 550px; margin-top:12px;">
  <div class="stack">
    <div class="card" style="--cacc:#22d3ee; flex:1;">
      <div class="card-hdr">Kiến Trúc Tách Tiến Trình Python CV ↔ Godot 4.7</div>
      <ul class="blist compact">
        <li><b class="cyan">Khởi chạy &amp; Dự phòng:</b> Godot tự chạy Python ẩn (<code>--embedded</code>), tự fallback sang bàn phím nếu thiếu webcam.</li>
        <li><b class="cyan">3 Cổng UDP nội bộ:</b> <b class="gold">5055</b> (JSON hành động, trễ <b class="em">&lt; 1 ms</b>), <b class="gold">5056</b> (JPEG 240×180 + skeleton lên khung <b>PiP</b>), <b class="gold">5057</b> (lệnh ngược RESET, QUIT).</li>
        <li><b class="cyan">UnifiedInputManager.gd:</b> Logic <b class="gold">OR</b> song song Bàn phím + Camera, <b>Anti-IDLE Overwrite</b> &amp; chống dội dùng chung.</li>
      </ul>
    </div>
    <div class="card" style="--cacc:#fbbf24; flex:1;">
      <div class="card-hdr">Pipeline cv_engine (HandExtractor + Classifier + PoseHoldTimer)</div>
      <ul class="blist compact">
        <li><b class="gold">Trích xuất 21 điểm khớp:</b> Luồng <code>ThreadedCamera</code> đọc webcam độc lập, giải mã tối đa 2 tay × 21 khớp.</li>
        <li><b class="gold">Phân loại hình học bất biến:</b> Chuẩn hóa theo tỷ lệ khoảng cách tới cổ tay (<code>WRIST = 0</code>), trục bàn tay (<code>WRIST → MIDDLE_MCP</code>) &amp; tương quan 2 tay (<code class="cyan">+, X</code>).</li>
        <li><b class="gold">PoseHoldTimer:</b> Đòn xung giữ <code class="em">140–160ms</code> + cooldown; tư thế duy trì phản hồi nhanh <code class="cyan">60–80ms</code>.</li>
      </ul>
    </div>
  </div>
  <div class="stack">
    <div class="img-card" style="--bcol:#22d3ee; height: 220px;">
      <img src="images/slide_11_giao_dien_hud_va_khung_cv.png" alt="HUD + PiP">
      <div class="img-cap">Giao diện HUD đầy đủ kèm khung PiP Webcam góc trái dưới</div>
    </div>
    <div class="img-card" style="--bcol:#fbbf24; height: 222px;">
      <img src="images/slide_12_cv_khung_xuong_21_diem_demo.png" alt="21-point hand skeleton">
      <div class="img-cap">Khung xương 21 điểm MediaPipe Hands &amp; thanh Hold Progress</div>
    </div>
  </div>
</div>"""
    slides_html.append(slide_wrap(6, "PHẦN 3  •  KIẾN TRÚC KỸ THUẬT & CV PIPELINE", "Kiến Trúc Tách Tiến Trình (UDP Bridge) & Nhận Dạng Bàn Tay Thời Gian Thực", "#22d3ee", s6_body))

    # Slide 7
    s7_body = """
<div class="two-col" style="grid-template-columns: 595px 571px;">
  <div class="stack">
    <div class="card" style="--cacc:#22d3ee;">
      <div class="card-hdr">Học Sâu Chuỗi Thời Gian (T = 24 frame, 33 khớp Pose)</div>
      <ul class="blist compact" style="margin-bottom:6px;">
        <li><b class="cyan">Đặc trưng:</b> Tọa độ chuẩn hóa + vận tốc ΔP<sub>t</sub> + gia tốc Δ²P<sub>t</sub> + góc cơ sinh học (<code class="gold">155d</code> nửa thân / <code class="gold">243d</code> toàn thân).</li>
        <li><b class="cyan">Stress-test:</b> Nhiễu σ ∈ [0.022, 0.048], lệch pha ±6 frame, che khuất khớp:</li>
      </ul>
      <table class="gtable" style="margin-bottom:6px;">
        <thead><tr><th>Kiến trúc</th><th>Nửa thân F1</th><th>Toàn thân F1</th><th>Tham số / Latency</th><th>FTR Lọc</th></tr></thead>
        <tbody>
          <tr class="hi"><td><b>TCN (Dilated Conv1D)</b></td><td class="c cyan"><b>93.68%</b></td><td class="c cyan"><b>97.74%</b></td><td>616K • 3.21–4.38 ms</td><td class="c em"><b>0.00%</b></td></tr>
          <tr><td>Temporal Transformer</td><td class="c">90.98%</td><td class="c">87.72%</td><td>328K • 1.01 ms (~989 FPS)</td><td class="c em"><b>0.00%</b></td></tr>
          <tr><td>BiLSTM-Attention</td><td class="c">90.78%</td><td class="c">88.83%</td><td>781K • 1.44 ms</td><td class="c em"><b>0.00%</b></td></tr>
        </tbody>
      </table>
      <ul class="blist compact">
        <li><b class="em">Hậu xử lý (EMA + Motion Energy Gate + Hysteresis + Cooldown):</b> Giảm FTR trên 400 cửa sổ nhiễu từ 11.50%–21.00% xuống <code class="em">0.00%</code>.</li>
      </ul>
    </div>
    <div class="card" style="--cacc:#a855f7; flex:1;">
      <div class="card-hdr">Đồ Họa &amp; Âm Thanh 3D Godot 4.7 Forward+</div>
      <ul class="blist compact">
        <li><b class="violet">Hoạt ảnh 65 xương (FighterAnimator.gd + OutfitBuilder.gd):</b> Nội suy <code>slerp</code> 19 trạng thái + trang phục gắn xương <code>BoneAttachment3D</code>.</li>
        <li><b class="violet">Sân đấu 4 chủ đề (ArenaBuilder.gd):</b> Sinh theo <code>THEME_SEEDS</code>, khán giả NPC, mặt đường ướt (<code>wet_cyber_asphalt.gdshader</code>), rào hologram (<code>arena_boundary_barrier.gdshader</code>), <code>ui_energy_bar.gdshader</code> &amp; <code>SoundManager</code> crossfade BGM.</li>
      </ul>
    </div>
  </div>
  <div class="stack">
    <div class="img-card white-bg" style="--bcol:#22d3ee; height: 216px;">
      <img src="images/slide_13a_bieu_do_so_sanh_mo_hinh.png" alt="Model comparison">
      <div class="img-cap">So sánh BiLSTM-Attn, TCN &amp; Transformer (Accuracy, Latency &amp; Anti-FTR)</div>
    </div>
    <div class="two-col" style="grid-template-columns: 274px 283px; gap:14px;">
      <div class="img-card white-bg" style="--bcol:#10b981; height: 330px;">
        <img src="images/slide_13b_ma_tran_nham_lan_tcn.png" alt="TCN confusion matrix">
        <div class="img-cap">Ma trận nhầm lẫn TCN (9 hành động)</div>
      </div>
      <div class="stack" style="gap:10px;">
        <div class="img-card" style="--bcol:#a855f7; height: 210px;">
          <img src="images/slide_14b_san_dau_3d_va_shader_neon.png" alt="3D arena shader">
          <div class="img-cap">Sân đấu 3D &amp; Shader phản chiếu neon</div>
        </div>
        <div class="card" style="--cacc:#fbbf24; height: 110px; padding:8px 12px;">
          <div class="card-hdr" style="margin-bottom:4px; font-size:11.5px;">ĐIỂM NHẤN KỸ THUẬT</div>
          <ul class="blist compact" style="font-size:11px;">
            <li><b class="cyan">TCN:</b> 97.74% F1 (Full-body)</li>
            <li><b class="cyan">Transformer:</b> 1.01 ms CPU</li>
            <li><b class="em">Post-filter:</b> 0.00% False Trigger</li>
          </ul>
        </div>
      </div>
    </div>
  </div>
</div>"""
    slides_html.append(slide_wrap(7, "PHẦN 3  •  TEMPORAL DL & ĐỒ HỌA 3D GODOT 4.7", "Nghiên Cứu Temporal Action Recognition & Kiến Trúc Game 3D Godot 4.7", "#a855f7", s7_body))

    # Slide 8
    s8_body = """
<div class="two-col" style="grid-template-columns: 620px 544px;">
  <div class="stack">
    <div class="card" style="--cacc:#10b981; flex:1;">
      <div class="card-hdr">Kiểm Thử Tự Động &amp; Thực Nghiệm (TelemetryLogger.gd)</div>
      <ul class="blist">
        <li><b class="em">Kiểm tra tĩnh &amp; Shader:</b> <code>check_godot_project.py</code> (0 errors, 0 warnings) • <code>compile_shaders.gd</code> • <code>verify_arenas.gd</code> (<b class="gold">48/48</b> cấu hình sân đấu).</li>
        <li><b class="em">End-to-End 4 chương &amp; CV:</b> <code>HeadlessSmokeTest.tscn</code> (trọn 4 chương: <b class="cyan">0 SCRIPT ERROR, 0 ObjectDB leak</b>) • <code>test_e2e.py</code> (<b class="gold">9/9</b> cử chỉ tay &amp; UDP).</li>
        <li><b class="em">Log so sánh CV vs Bàn phím:</b> Tự xuất <code>user://playtest_comparison.csv</code> ghi chế độ chơi, thời gian qua màn, Max Combo, Phản chấn, độ trễ CV (ms) &amp; FPS.</li>
      </ul>
    </div>
    <div class="card" style="--cacc:#fbbf24; flex:1;">
      <div class="card-hdr">Tổng Kết, Hạn Chế &amp; Hướng Phát Triển</div>
      <ul class="blist">
        <li><b class="em">Đạt được:</b> Game đối kháng 3D 4 chương hoàn chỉnh điều khiển qua MediaPipe Hands; kiểm chứng <b class="cyan">TCN đạt 93.68%–97.74% Macro-F1</b> &amp; <b class="em">0.00% FTR</b>.</li>
        <li><b class="red">Hạn chế:</b> Local PvP mới hỗ trợ 1 webcam (P1) + bàn phím (P2); cần thu thêm dữ liệu thực tế đa ánh sáng qua <code>collect_my_data.bat</code>.</li>
        <li><b class="gold">Mở rộng:</b> Lượng tử hóa mô hình sang <b class="cyan">ONNX / TorchScript</b>; hỗ trợ <b class="cyan">Online PvP (ENet/WebSocket)</b> hoặc <b class="cyan">Dual-Camera 2-Player CV</b>.</li>
      </ul>
    </div>
  </div>
  <div class="stack">
    <div class="img-card" style="--bcol:#10b981; height: 274px;">
      <img src="images/slide_15_man_hinh_ket_thuc_thong_ke.png" alt="End stats">
      <div class="img-cap">Màn hình tổng kết thống kê Combo, Phản chấn &amp; độ trễ CV</div>
    </div>
    <div class="img-card" style="--bcol:#fbbf24; height: 274px;">
      <img src="images/slide_16_ket_thuc_chien_thang_toan_do.png" alt="Campaign ending">
      <div class="img-cap">Kết thúc chiến dịch Chương 4: Bình minh trên Tân Cảng</div>
    </div>
  </div>
</div>"""
    slides_html.append(slide_wrap(8, "PHẦN 4  •  KIỂM CHỨNG & TỔNG KẾT", "Kiểm Chứng Tự Động, Thực Nghiệm CV vs Bàn Phím & Hướng Phát Triển", "#10b981", s8_body))

    doc = f"""<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8">
<title>Quyền Vương Đường Phố — Slide Thuyết Trình</title>
<style>
  @font-face {{ font-family: 'Be Vietnam Pro'; src: url('../godot_game/assets_new/ui/fonts/BeVietnamPro-Regular.ttf'); font-weight: 400; }}
  @font-face {{ font-family: 'Be Vietnam Pro'; src: url('../godot_game/assets_new/ui/fonts/BeVietnamPro-Bold.ttf'); font-weight: 700; }}
  @font-face {{ font-family: 'Chakra Petch'; src: url('../godot_game/assets_new/ui/fonts/ChakraPetch-SemiBold.ttf'); font-weight: 600; }}
  @font-face {{ font-family: 'Chakra Petch'; src: url('../godot_game/assets_new/ui/fonts/ChakraPetch-Bold.ttf'); font-weight: 700; }}

  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  html, body {{
    background: #03060c;
    color: #f1f5f9;
    font-family: 'Be Vietnam Pro', 'Segoe UI', sans-serif;
    overflow-x: hidden;
  }}

  .deck-toolbar {{
    position: fixed; bottom: 14px; right: 16px; z-index: 999;
    display: flex; gap: 8px; align-items: center;
    background: rgba(14, 23, 42, 0.92); border: 1px solid #263554;
    padding: 6px 12px; border-radius: 999px; font-size: 12px;
    box-shadow: 0 8px 24px rgba(0,0,0,0.5);
  }}
  .deck-toolbar button {{
    background: #131f38; color: #f1f5f9; border: 1px solid #334155;
    padding: 4px 10px; border-radius: 6px; cursor: pointer; font-family: inherit; font-weight: 700;
  }}
  .deck-toolbar button:hover {{ border-color: #22d3ee; color: #22d3ee; }}
  .notes-drawer {{
    position: fixed; left: 20px; bottom: 14px; z-index: 998; max-width: 780px;
    background: rgba(14, 23, 42, 0.95); border: 1px solid #fbbf24;
    border-radius: 10px; padding: 10px 14px; font-size: 13px; line-height: 1.45;
    display: none; color: #e2e8f0;
  }}
  .notes-drawer.open {{ display: block; }}

  .stage {{
    display: flex; flex-direction: column; align-items: center; gap: 24px; padding: 20px 0 64px;
  }}
  .slide {{
    width: 1280px; height: 720px; position: relative; overflow: hidden;
    background: #070b14; border: 1px solid #1e293b;
    display: flex; flex-direction: column;
    box-shadow: 0 20px 50px rgba(0,0,0,0.65);
  }}
  .top-stripe, .bottom-stripe {{ height: 5px; width: 100%; background: var(--accent); flex-shrink: 0; }}
  .bottom-stripe {{ position: absolute; bottom: 0; left: 0; }}

  .hdr {{ padding: 14px 48px 0; flex-shrink: 0; }}
  .badge {{
    display: inline-block; padding: 3px 14px; border-radius: 999px;
    background: #131f38; border: 1px solid var(--accent);
    color: var(--accent); font-size: 11px; font-weight: 700; letter-spacing: 0.4px;
    margin-bottom: 6px;
  }}
  .slide-title {{
    font-family: 'Chakra Petch', 'Be Vietnam Pro', sans-serif;
    font-size: 25px; font-weight: 700; color: #f8fafc; line-height: 1.18;
  }}
  .hdr-line {{ height: 2px; background: #263554; margin-top: 8px; position: relative; }}
  .hdr-line span {{ position: absolute; left: 0; top: 0; width: 210px; height: 2.5px; background: var(--accent); }}

  .content {{ flex: 1; padding: 14px 48px 10px; display: flex; flex-direction: column; min-height: 0; }}
  .ftr {{
    height: 34px; padding: 0 48px; border-top: 1px solid #263554;
    display: flex; justify-content: space-between; align-items: center;
    font-size: 11px; color: #94a3b8; flex-shrink: 0;
  }}
  .ftr-num {{ color: var(--accent); font-weight: 700; }}

  .two-col {{ display: grid; gap: 18px; flex: 1; min-height: 0; }}
  .three-col {{ display: grid; grid-template-columns: repeat(3, 1fr); gap: 16px; }}
  .four-col {{ display: grid; grid-template-columns: repeat(4, 1fr); gap: 14px; }}
  .stack {{ display: flex; flex-direction: column; gap: 12px; min-height: 0; }}

  .card {{
    background: #0e172a; border: 1px solid #263554; border-radius: 10px;
    padding: 11px 15px; display: flex; flex-direction: column;
  }}
  .card-hdr {{
    font-family: 'Chakra Petch', 'Be Vietnam Pro', sans-serif;
    font-size: 15px; font-weight: 700; color: var(--cacc);
    border-left: 4px solid var(--cacc); padding-left: 9px; margin-bottom: 8px;
  }}
  .blist {{ list-style: none; display: flex; flex-direction: column; gap: 7px; font-size: 13px; line-height: 1.38; color: #f1f5f9; }}
  .blist.compact {{ gap: 5px; font-size: 12.2px; line-height: 1.32; }}
  .blist li::before {{ content: ""; }}
  code {{ font-family: 'Consolas', monospace; font-size: 0.93em; color: #cbd5e1; }}
  .gold {{ color: #fbbf24; }} .cyan {{ color: #22d3ee; }} .red {{ color: #f43f5e; }} .em {{ color: #10b981; }} .violet {{ color: #a855f7; }}

  .img-card {{
    background: #0e172a; border: 1.5px solid var(--bcol); border-radius: 10px;
    overflow: hidden; display: flex; flex-direction: column; padding: 5px;
  }}
  .img-card.white-bg {{ background: #ffffff; }}
  .img-card img {{ width: 100%; flex: 1; min-height: 0; object-fit: contain; display: block; }}
  .img-cap {{
    background: #131f38; color: #cbd5e1; font-size: 11px; font-style: italic;
    text-align: center; padding: 5px 8px; border-radius: 6px; margin-top: 4px; flex-shrink: 0;
  }}

  /* Cover */
  .cover-grid {{ display: grid; grid-template-columns: 520px 640px; gap: 26px; padding: 36px 48px 24px; flex: 1; }}
  .cover-left {{ display: flex; flex-direction: column; }}
  .cover-title {{
    font-family: 'Chakra Petch', 'Be Vietnam Pro', sans-serif;
    font-size: 48px; font-weight: 700; color: #fbbf24; line-height: 1.06; margin-top: 10px;
  }}
  .cover-sub {{ font-size: 18px; font-weight: 700; color: #f1f5f9; margin-top: 10px; line-height: 1.32; }}
  .cover-rule {{ width: 220px; height: 4px; background: #f43f5e; margin: 14px 0 16px; }}
  .info-chip {{
    background: #0e172a; border: 1px solid #263554; border-left: 6px solid var(--chip);
    border-radius: 8px; padding: 9px 14px; margin-bottom: 10px;
  }}
  .chip-lbl {{ font-size: 12px; font-weight: 700; color: var(--chip); margin-bottom: 3px; }}
  .chip-val {{ font-size: 12px; color: #cbd5e1; line-height: 1.35; }}
  .cover-foot {{ margin-top: auto; font-size: 11px; color: #94a3b8; font-style: italic; }}
  .cover-right {{ display: flex; flex-direction: column; gap: 14px; padding-top: 32px; }}
  .roadmap-box {{ background: #131f38; border: 1px solid #263554; border-radius: 10px; padding: 11px 16px; }}
  .rm-title {{ font-size: 12px; font-weight: 700; color: #22d3ee; margin-bottom: 6px; }}
  .rm-grid {{ display: grid; grid-template-columns: 1fr 1fr; gap: 5px 14px; font-size: 12px; color: #cbd5e1; }}

  /* Slide 3 Grid */
  .grid-2x2 {{ display: grid; grid-template-columns: 1fr 1fr; grid-template-rows: 1fr 1fr; gap: 14px; flex: 1; }}
  .ch-card {{
    background: #0e172a; border: 1.5px solid var(--cacc); border-radius: 10px;
    overflow: hidden; display: flex; flex-direction: column;
  }}
  .ch-top {{
    background: #131f38; padding: 6px 14px; display: flex; justify-content: space-between; align-items: center;
    font-size: 12.5px; font-weight: 700; color: var(--cacc);
  }}
  .ch-top code {{ font-size: 11px; color: #94a3b8; }}
  .ch-body {{ display: grid; grid-template-columns: 1fr 286px; gap: 10px; padding: 10px 12px; flex: 1; align-items: center; }}
  .ch-boss {{ font-size: 15px; font-weight: 700; color: #f8fafc; margin-bottom: 2px; }}
  .ch-stats {{ font-size: 11px; font-weight: 700; color: var(--cacc); margin-bottom: 6px; }}
  .ch-img {{ border: 1px solid #263554; border-radius: 6px; overflow: hidden; height: 162px; display:flex; align-items:center; background:#070b14; }}
  .ch-img img {{ width: 100%; height: 100%; object-fit: cover; }}

  /* Tables */
  .gtable {{ width: 100%; border-collapse: collapse; font-size: 11.5px; }}
  .gtable th, .gtable td {{ border: 1px solid #263554; padding: 4px 7px; text-align: left; }}
  .gtable th {{ background: #131f38; color: #fbbf24; font-weight: 700; }}
  .gtable td {{ background: #090f1d; color: #f1f5f9; }}
  .gtable tr:nth-child(even) td {{ background: #0e172a; }}
  .gtable tr.hi td {{ background: #10203a; }}
  .gtable td.key {{ text-align: center; color: #fbbf24; font-family: 'Consolas', monospace; font-weight: 700; }}
  .gtable td.c {{ text-align: center; }}
  .gtable td code {{ color: #22d3ee; font-weight: 700; }}

  /* Flow row Slide 6 */
  .flow-row {{ display: flex; align-items: center; justify-content: space-between; gap: 6px; }}
  .fbox {{
    flex: 1; background: #131f38; border: 1.5px solid var(--facc); border-radius: 9px;
    padding: 8px 10px; text-align: center;
  }}
  .ft {{ font-size: 13px; font-weight: 700; color: var(--facc); margin-bottom: 3px; }}
  .fs {{ font-size: 11px; color: #cbd5e1; line-height: 1.3; }}
  .farr {{ font-size: 18px; color: #fbbf24; font-weight: 700; }}

  body.present-mode .stage {{ padding: 0; gap: 0; height: 100vh; justify-content: center; }}
  body.present-mode .slide {{ display: none; transform-origin: center; }}
  body.present-mode .slide.active {{ display: flex; }}

  @media print {{
    @page {{ size: 1280px 720px; margin: 0; }}
    .deck-toolbar, .notes-drawer {{ display: none !important; }}
    .stage {{ padding: 0; gap: 0; }}
    .slide {{ box-shadow: none; border: none; page-break-after: always; display: flex !important; }}
  }}
</style>
</head>
<body>
<div class="stage" id="stage">
  {"".join(slides_html)}
</div>
<div class="notes-drawer" id="notesBox"></div>
<div class="deck-toolbar">
  <button onclick="toggleMode()" id="modeBtn">Trình chiếu [F]</button>
  <button onclick="prevSlide()">◀</button>
  <span id="counter">1 / 8</span>
  <button onclick="nextSlide()">▶</button>
  <button onclick="toggleNotes()">Lời thuyết trình [N]</button>
</div>
<script>
  let cur = 1;
  const slides = [...document.querySelectorAll('.slide')];
  function update() {{
    slides.forEach(s => s.classList.toggle('active', Number(s.dataset.slide) === cur));
    document.getElementById('counter').textContent = cur + ' / ' + slides.length;
    const active = slides[cur - 1];
    document.getElementById('notesBox').innerHTML = '<b>Lời thuyết trình Slide ' + cur + ':</b> ' + active.dataset.note;
    if (!document.body.classList.contains('present-mode')) {{
      active.scrollIntoView({{ behavior: 'smooth', block: 'center' }});
    }}
  }}
  function nextSlide() {{ cur = Math.min(slides.length, cur + 1); update(); }}
  function prevSlide() {{ cur = Math.max(1, cur - 1); update(); }}
  function toggleNotes() {{ document.getElementById('notesBox').classList.toggle('open'); }}
  function toggleMode() {{
    document.body.classList.toggle('present-mode');
    document.getElementById('modeBtn').textContent = document.body.classList.contains('present-mode') ? 'Cuộn xem [F]' : 'Trình chiếu [F]';
    update();
  }}
  document.addEventListener('keydown', e => {{
    if (e.key === 'ArrowRight' || e.key === 'PageDown' || e.key === ' ') {{ e.preventDefault(); nextSlide(); }}
    if (e.key === 'ArrowLeft' || e.key === 'PageUp') {{ e.preventDefault(); prevSlide(); }}
    if (e.key.toLowerCase() === 'n') toggleNotes();
    if (e.key.toLowerCase() === 'f') toggleMode();
  }});
  update();
</script>
</body>
</html>
"""
    HTML_OUT.write_text(doc, encoding="utf-8")
    print(f"Saved HTML: {HTML_OUT}")


if __name__ == "__main__":
    build_pptx()
    build_html()
