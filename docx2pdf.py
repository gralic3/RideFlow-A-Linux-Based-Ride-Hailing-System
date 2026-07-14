"""
docx → PDF 转换 (fpdf2 + 中文字体)
=====================================
直接读 docx 的段落/表格/代码块，按元素生成 PDF。
中文字体：宋体(正文) + 黑体(标题) + Consolas(代码)
"""

import os
import re
from docx import Document
from fpdf import FPDF


WORK = r"C:\Users\a1442\Desktop\linux大作业\work"
SRC_DOCX = os.path.join(WORK, "23软件本科2班-2023103010099-杨明宇-期末试卷.docx")
PDF_FILE = os.path.join(WORK, "23软件本科2班-2023103010099-杨明宇-期末试卷.pdf")

FONT_DIR = r"C:\Windows\Fonts"
FONT_SONG  = os.path.join(FONT_DIR, "simsun.ttc")   # 宋体
FONT_HEI   = os.path.join(FONT_DIR, "simhei.ttf")   # 黑体
FONT_KAI   = os.path.join(FONT_DIR, "simkai.ttf")   # 楷体
FONT_CONSO = os.path.join(FONT_DIR, "consola.ttf")  # Consolas (等宽)

# 中文标点 → 数字占位(避免 fpdf2 在某些字符上抽风)
def safe(s: str) -> str:
    if not s: return ""
    # 去掉所有控制字符
    s = re.sub(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]", "", s)
    return s

def has_cjk(s: str) -> bool:
    return any('\u4e00' <= ch <= '\u9fff' for ch in s)


class NetcarPDF(FPDF):

    def __init__(self):
        super().__init__(orientation="P", unit="mm", format="A4")
        self.set_auto_page_break(auto=True, margin=18)
        self.add_font("Song",  "", FONT_SONG,  uni=True)
        self.add_font("Hei",   "", FONT_HEI,   uni=True)
        self.add_font("Kai",   "", FONT_KAI,   uni=True)
        self.add_font("Mono",  "", FONT_CONSO, uni=True)
        # fpdf2 不喜欢 TTC 的 index,有时会重命名
        # 如果 consola 失败则退化到宋体
        self.set_margins(left=20, top=22, right=20)
        self.set_auto_page_break(auto=True, margin=22)
        self.lh = 5.8  # 默认正文行距

    def header(self):
        # 装订线 + 顶栏
        self.set_y(8)
        self.set_font("Song", "", 8.5)
        self.set_text_color(110, 110, 110)
        self.cell(0, 4, "广东科技学院 2025-2026 学年第二学期  《Linux 原理与应用》期末大作业 A 卷",
                  new_x="LMARGIN", new_y="NEXT", align="C")
        self.set_draw_color(170, 170, 170)
        self.line(20, 13, 190, 13)
        self.set_text_color(0, 0, 0)
        self.set_y(16)

    def footer(self):
        # 装订线 + 页码
        self.set_y(-12)
        self.set_draw_color(190, 190, 190)
        self.set_line_width(0.1)
        self.set_dash_pattern(1, 1.5)
        self.line(10, self.get_y() + 5, 14, self.get_y() + 5)
        self.set_dash_pattern()
        self.set_font("Song", "", 8.5)
        self.set_text_color(110, 110, 110)
        self.cell(0, 5, f"— 第 {self.page_no()} 页 —",
                  new_x="LMARGIN", new_y="NEXT", align="C")
        self.set_text_color(0, 0, 0)

    def add_para(self, text, font="Song", size=10.5, bold=False, align="L",
                 color=(0,0,0), lh=None, bg=None, indent=False):
        text = safe(text).strip()
        if not text: return
        if lh is None: lh = self.lh
        self.set_font("Hei" if bold else font, "", size)
        self.set_text_color(*color)
        avail_w = self.w - self.l_margin - self.r_margin
        if indent:
            self.set_x(self.l_margin + 7)
            avail_w -= 7
        if bg:
            # 估算行数上背景色
            self.set_fill_color(*bg)
            self.set_x(self.l_margin)  # 背景覆盖整宽
            self.multi_cell(avail_w + 7, lh, text, fill=True, align=align)
        else:
            self.multi_cell(avail_w, lh, text, align=align)
        self.ln(0.5)
        self.set_text_color(0, 0, 0)

    def add_code(self, code, size=8):
        """代码块 - 中文走宋体,英文/符号走 Consolas"""
        code = safe(code)
        if not code: return
        avail_w = self.w - self.l_margin - self.r_margin
        self.set_fill_color(242, 242, 242)
        for line in code.splitlines():
            # 检测是否含中文 - 含中文走宋体
            line_disp = line if line else " "
            if any('\u4e00' <= ch <= '\u9fff' for ch in line):
                self.set_font("Song", "", size)
            else:
                self.set_font("Mono", "", size)
            self.set_text_color(40, 40, 40)
            self.set_x(self.l_margin)
            self.cell(avail_w, 4.2, line_disp, fill=True,
                      new_x="LMARGIN", new_y="NEXT")
        self.ln(1.5)
        self.set_text_color(0, 0, 0)

    def add_table(self, table):
        """渲染 docx 表格 - 多行 cell + 自适应高度"""
        if not table.rows: return
        ncols = len(table.columns)
        avail_w = self.w - self.l_margin - self.r_margin
        # 按 docx 列宽比例分配
        col_w_doc = [c.width for c in table.columns] if all(c.width for c in table.columns) else None
        if col_w_doc and all(w and w > 0 for w in col_w_doc):
            total = sum(col_w_doc)
            col_w = [avail_w * w / total for w in col_w_doc]
        else:
            col_w = [avail_w / ncols] * ncols

        for ri, row in enumerate(table.rows):
            # 收集每列文本
            cell_texts = []
            for cell in row.cells:
                t = safe("".join(p.text for p in cell.paragraphs))
                cell_texts.append(t)
            # 计算每列行高(根据本列宽度 + 文字)
            # 中文按 2 倍宽算
            line_h = 4.5
            heights = []
            for ci, t in enumerate(cell_texts):
                cw = col_w[ci] - 2  # 减去内边距
                # 一行大约能放 cw/2 个汉字 或 cw 个英文字符
                max_chars_per_line = max(int(cw / 1.6), 4)
                # 估算行数
                # 计算按"汉字数" + "英文数"近似
                cjk_n = sum(1 for ch in t if '\u4e00' <= ch <= '\u9fff')
                other = len(t) - cjk_n
                chars = cjk_n * 2 + other
                n_lines = max(1, (chars + max_chars_per_line - 1) // max_chars_per_line)
                heights.append(line_h * n_lines + 1.5)
            row_h = max(heights) if heights else 8
            row_h = max(row_h, 8)  # 最小行高

            # 起始位置
            x_start = self.l_margin
            y_start = self.get_y()
            # 填色
            if ri == 0:
                self.set_fill_color(218, 230, 242)
            else:
                self.set_fill_color(255, 255, 255)

            for ci, t in enumerate(cell_texts):
                x = self.l_margin + sum(col_w[:ci])
                self.set_xy(x, y_start)
                self.set_font("Hei" if ri == 0 else "Song", "", 9 if ri == 0 else 8.5)
                self.set_text_color(0, 0, 0)
                align = "C"
                self.multi_cell(col_w[ci], line_h, t, border=1,
                                align=align, fill=True,
                                new_x="RIGHT", new_y="TOP",
                                max_line_height=line_h)
            # 推进 y
            self.set_y(y_start + row_h)
            self.set_x(self.l_margin)
        self.ln(2)
        self.set_text_color(0, 0, 0)

    def add_h1(self, text):
        self.set_font("Hei", "", 16)
        self.set_text_color(0, 0, 0)
        self.ln(3)
        self.multi_cell(0, 9, safe(text), align="C")
        self.ln(2)

    def add_h2(self, text):
        self.set_font("Hei", "", 13)
        self.ln(2)
        self.multi_cell(0, 7.5, safe(text))
        # 下划线
        y = self.get_y() + 0.5
        self.set_draw_color(180, 180, 180)
        self.line(self.l_margin, y, self.w - self.r_margin, y)
        self.ln(2.5)

    def add_h3(self, text):
        self.set_font("Hei", "", 11.5)
        self.ln(1.5)
        self.multi_cell(0, 6.5, safe(text))
        self.ln(0.5)


# ============== 主体 ==============
def is_code_paragraph(p) -> bool:
    """判断 docx 段落是不是代码块(灰底)"""
    try:
        shd = p._element.get_or_add_pPr().find(
            "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}shd"
        )
        if shd is not None:
            fill = shd.get(
                "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}fill"
            )
            if fill and fill.upper() == "F2F2F2":
                return True
    except Exception:
        pass
    return False


def main():
    print(f"[INFO] 读取: {SRC_DOCX}")
    doc = Document(SRC_DOCX)
    pdf = NetcarPDF()
    pdf.add_page()

    body = doc.element.body
    para_iter = iter(doc.paragraphs)
    tbl_iter = iter(doc.tables)

    # 简单按 body 子元素顺序遍历
    for child in body.iterchildren():
        tag = child.tag.split("}")[-1]
        if tag == "p":
            # 找到这个 paragraph 对象
            p = next((p for p in doc.paragraphs if p._element is child), None)
            if p is None: continue
            text = safe(p.text)
            style = p.style.name if p.style else ""
            # 跳过空段落
            if not text and not is_code_paragraph(p): continue

            # 代码块
            if is_code_paragraph(p):
                pdf.add_code(text if text else " ")
                continue

            # 标题判断
            if "标题 1" in style or "Heading 1" in style or text.startswith("★"):
                pdf.add_h1(text)
            elif "标题 2" in style or "Heading 2" in style or text.startswith("一、") or \
                 text.startswith("二、") or text.startswith("三、") or \
                 text.startswith("四、") or text.startswith("五、") or \
                 text.startswith("六、") or text.startswith("七、") or \
                 text.startswith("八、") or text.startswith("九、") or \
                 text.startswith("十、"):
                pdf.add_h2(text)
            elif "标题 3" in style or "Heading 3" in style:
                pdf.add_h3(text)
            else:
                # 检查是否含 run.bold 标记(我自加的 h1/h2 没显式 style)
                if any(r.bold for r in p.runs) and len(p.runs) <= 2 and len(text) < 30:
                    # 可能是手动加粗的小标题
                    pdf.set_font("Hei", "", 12)
                    pdf.ln(1.5)
                    pdf.multi_cell(0, 7, text)
                    pdf.ln(0.5)
                else:
                    pdf.add_para(text, size=10.5)
        elif tag == "tbl":
            t = next((t for t in doc.tables if t._element is child), None)
            if t is not None:
                pdf.add_table(t)

    pdf.output(PDF_FILE)
    size = os.path.getsize(PDF_FILE)
    print(f"[OK] 保存: {PDF_FILE}")
    print(f"[OK] 大小: {size/1024:.1f} KB")
    print(f"[OK] 页数: {pdf.page_no()}")


if __name__ == "__main__":
    main()
