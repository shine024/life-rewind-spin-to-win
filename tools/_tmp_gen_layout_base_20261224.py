# -*- coding: utf-8 -*-
# 临时脚本：主界面结构底稿 v7（最终定案版 1280×720）
# 定案规则（本轮拍板）：
# 1) 轮盘=绝对主角（大、居视觉中心）；2) 科目属性=顶栏紧凑条；
# 3) 方法/习惯=图标列表（非图表/表格），悬停出说明；4) 物品栏=底部抽屉（可增减）；
# 5) 双向习惯：正向累计点亮/负向纠缠固化（红蓝边区分，进度点数可见）；
# 6) 视觉红线：成人复古档案感，禁止教育APP/儿童手抄报感。
# 机制链：时间(课表固定) × 行为(随机刷) = 收获；行为+时间=习惯(双向)；领悟=方法(盘外加成)；方法/习惯全图标化。
import io
import sys
from PIL import Image, ImageDraw, ImageFont

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")

W, H = 1280, 720
PAPER = (243, 238, 226)   # 米黄纸
INK = (37, 33, 26)
RED = (184, 55, 48)       # 负向/主CTA 砖红（降饱和成人感）
NAVY = (34, 59, 94)       # 正向/系统 墨蓝
GOLD = (158, 113, 28)     # 积分
CELL = (255, 253, 248)    # 课时米白
PLAY = (247, 230, 224)    # 玩耍浅红
BEH = (231, 237, 246)     # 行为浅蓝
MUTED = (133, 124, 109)
LINE = (213, 199, 174)

def center(d, box, text, font, fill=INK):
    x0, y0, x1, y1 = box
    bb = d.textbbox((0, 0), text, font=font)
    tw, th = bb[2]-bb[0], bb[3]-bb[1]
    d.text((x0+(x1-x0-tw)/2, y0+(y1-y0-th)/2), text, font=font, fill=fill)

def icon_sq(d, x, y, s, label, fill, tcol, f):
    d.rounded_rectangle((x, y, x+s, y+s), radius=8, fill=fill, outline=INK, width=2)
    bb = d.textbbox((0, 0), label, font=f)
    tw, th = bb[2]-bb[0], bb[3]-bb[1]
    d.text((x+(s-tw)/2, y+(s-th)/2), label, font=f, fill=tcol)

def main():
    try:
        f12 = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 12)
        f13 = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 13)
        f14 = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 14)
        f16 = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 16)
        f18 = ImageFont.truetype("C:/Windows/Fonts/msyh.ttc", 18)
        f22 = ImageFont.truetype("C:/Windows/Fonts/msyhbd.ttc", 22)
        f28 = ImageFont.truetype("C:/Windows/Fonts/msyhbd.ttc", 28)
    except Exception:
        f12 = f13 = f14 = f16 = f18 = f22 = f28 = ImageFont.load_default()

    img = Image.new("RGB", (W, H), PAPER)
    d = ImageDraw.Draw(img)
    # 纸感：细横线 + 边缘轻微暗角
    for y in range(0, H, 24):
        d.line([(0, y), (W, y)], fill=(236, 230, 216), width=1)

    # ================= 顶栏 0-76（紧凑条）=================
    d.rectangle((0, 0, W-1, 76), fill=(232, 236, 238), outline=INK, width=2)
    d.text((20, 10), "小学中·三年级", font=f18, fill=INK)
    d.text((20, 40), "第3周/8 · 第1世", font=f12, fill=MUTED)
    # 五维属性：图标+数值+细条（紧凑）
    stats = [("体46", RED), ("脑52", NAVY), ("情61", (60,110,80)), ("压38", GOLD), ("效55", (110,80,150))]
    x = 190
    for name, col in stats:
        d.text((x, 12), name, font=f14, fill=INK)
        d.rectangle((x, 36, x+52, 40), fill=(210, 205, 195))
        d.rectangle((x, 36, x+26, 40), fill=col)
        x += 64
    # 思考/逻辑/准备度
    d.text((530, 12), "思考12", font=f13, fill=INK)
    d.text((530, 36), "逻辑20·准备4", font=f12, fill=MUTED)
    # 积分
    d.text((660, 10), "积分 126", font=f22, fill=GOLD)
    d.text((660, 44), "重摇×2 · 抽取×1", font=f12, fill=MUTED)
    # 方法图标条（佩戴中，最多4）
    d.text((800, 12), "方法", font=f13, fill=MUTED)
    icon_sq(d, 838, 8, 40, "错", NAVY, (247,242,230), f16)
    icon_sq(d, 884, 8, 40, "阅", NAVY, (247,242,230), f16)
    icon_sq(d, 930, 8, 40, "＋", (225,220,208), MUTED, f16)
    icon_sq(d, 976, 8, 40, "＋", (225,220,208), MUTED, f16)
    # 习惯图标条
    d.text((800, 42), "习惯", font=f13, fill=MUTED)
    icon_sq(d, 838, 38, 34, "听", (43,147,103), (255,253,248), f13)
    icon_sq(d, 878, 38, 34, "作", (43,147,103), (255,253,248), f13)
    icon_sq(d, 918, 38, 34, "笔", (43,147,103), (255,253,248), f13)
    icon_sq(d, 958, 38, 34, "…", (225,220,208), MUTED, f13)
    # 负面（红框警示）
    d.text((1050, 12), "负面", font=f13, fill=RED)
    icon_sq(d, 1092, 10, 36, "闹", RED, (255,246,243), f14)
    # 系统按钮
    d.rounded_rectangle((1200, 18, 1262, 56), radius=10, fill=(210,205,192), outline=INK, width=2)
    center(d, (1200, 18, 1262, 56), "系统", f14, INK)

    # ================= 轮盘主区 =================
    bx, by, cell, gap = 40, 96, 92, 6   # 5×92+4×6=484
    # 棋盘外框（重装裱：双层边框像档案夹）
    d.rectangle((bx-16, by-16, bx+484+16, by+484+16), fill=(226, 220, 206), outline=INK, width=3)
    d.rectangle((bx-10, by-10, bx+484+10, by+484+10), outline=(150,140,120), width=1)

    courses = ["语文", "数学", "发呆", "自习", "玩耍", "英语", "体育", "数学", "阅读"]
    ring = {
        (0,0):("听讲",NAVY,True),(0,1):("作业",NAVY,True),(0,2):("举手",NAVY,True),(0,3):("打闹",RED,False),(0,4):("走神",RED,False),
        (1,0):("笔记",NAVY,True),(1,4):("晨读",NAVY,True),
        (2,0):("早睡",NAVY,True),(2,4):("闲聊",RED,False),
        (3,0):("复习",NAVY,True),(3,4):("预习",NAVY,True),
        (4,0):("错题",NAVY,True),(4,1):("整理",NAVY,True),(4,2):("阅读",NAVY,True),(4,3):("提问",NAVY,True),(4,4):("晨练",NAVY,True),
    }
    ci = 0
    for r in range(5):
        for c in range(5):
            x0 = bx + c*(cell+gap); y0 = by + r*(cell+gap)
            x1, y1 = x0+cell, y0+cell
            if 1 <= r <= 3 and 1 <= c <= 3:
                label = courses[ci]; ci += 1
                fill = PLAY if label in ("发呆","玩耍","阅读") else CELL
                d.rectangle((x0, y0, x1, y1), fill=fill, outline=INK, width=2)
                d.text((x0+8, y0+6), label, font=f16, fill=INK)
                # 课时小图标位
                d.rounded_rectangle((x0+8, y0+34, x0+cell-8, y0+cell-8), radius=8, outline=LINE, width=1)
            else:
                name, col, pos = ring[(r, c)]
                d.rectangle((x0, y0, x1, y1), fill=BEH, outline=INK, width=2)
                # 图标方块 + 名称
                icon_sq(d, x0+10, y0+8, 34, name[0], col, (255,253,248), f16)
                d.text((x0+10, y0+48), name, font=f14, fill=INK)
                # 习惯进度点（正向：4点累计；负向：纠缠警示）
                for k in range(4):
                    px = x0+52+k*9
                    filled = k < (3 if pos else 2)
                    d.ellipse((px, y0+56, px+7, y0+63), fill=(col if filled else (215,210,198)))
    # 邻接连线（行为→课时，红蓝圆珠笔）
    d.line([(bx+cell+4, by+4), (bx+cell+12, by+cell-6)], fill=RED, width=3)
    d.line([(bx+cell+4, by+2*(cell+gap)+2), (bx+2*(cell+gap)-4, by+cell+8)], fill=NAVY, width=3)
    d.text((bx+cell+14, by+12), "+1.4", font=f13, fill=RED)
    # 摇盘状态提示
    d.text((bx-16, by+484+22), "第3周 · 中央6课时+3玩耍(结构固定·位置随机) · 外圈16位滚12张行为卡", font=f12, fill=MUTED)
    d.text((bx+300, by+484+22), "行为贴课上→收益 · 习惯=行为+时间(点亮/固化) · 方法=领悟加成", font=f12, fill=NAVY)

    # ================= 右栏（窄条化，只留督导/工单/日志）=================
    rx = 560
    # 工单卡
    d.rounded_rectangle((rx, 96, rx+690, 210), radius=10, fill=CELL, outline=INK, width=2)
    d.text((rx+14, 106), "【督导工单 #017】", font=f18, fill=INK)
    d.text((rx+14, 134), "本周数学课有 ≥2 格邻接 ≥2 个正向行为", font=f13, fill=(90,84,72))
    d.rectangle((rx+14, 160, rx+334, 166), fill=(210,205,195))
    d.rectangle((rx+14, 160, rx+174, 166), fill=RED)
    d.text((rx+14, 174), "进度 1/2 · 奖励：本周数学经验 ×1.15", font=f12, fill=INK)
    d.rounded_rectangle((rx+520, 160, rx+586, 194), radius=8, fill=RED)
    center(d, (rx+520, 160, rx+586, 194), "接取", f14, (255,253,248))
    d.rounded_rectangle((rx+598, 160, rx+660, 194), radius=8, fill=PAPER, outline=INK, width=2)
    center(d, (rx+598, 160, rx+660, 194), "跳过", f14, INK)
    # 毒舌气泡
    d.rounded_rectangle((rx, 222, rx+690, 318), radius=10, fill=(229,235,244), outline=INK, width=2)
    d.text((rx+14, 232), "督导仪", font=f18, fill=NAVY)
    d.text((rx+14, 262), "“就这安排？前世你也是这么拖到最后一天的。”", font=f14, fill=INK)
    # 周事件
    d.rounded_rectangle((rx, 330, rx+690, 366), radius=8, fill=(249,240,212), outline=INK, width=2)
    d.text((rx+14, 338), "📝 周事件：突击小测——本周数学经验 ×1.3，压力 +2", font=f13, fill=INK)
    # 日志
    d.rounded_rectangle((rx, 378, rx+690, 578), radius=10, fill=(250, 246, 236), outline=INK, width=2)
    d.text((rx+14, 388), "本周结算流水", font=f14, fill=INK)
    flows = [
        ("❗ 数学课邻接加成 +1.4", RED),
        ("📖 阅读格：语文经验 +2.1", (60,110,80)),
        ("🎒 装备生效：玩耍 → 阅读", MUTED),
        ("💢 打闹纠缠 2/4 → 逼近「浮躁」", RED),
        ("💡 习惯进度：专注听讲 3/4", (110,80,150)),
    ]
    for i, (t, col) in enumerate(flows):
        d.text((rx+14, 414+i*26), t, font=f13, fill=col)
    d.text((rx+14, 552), "（下拉查看更旧 · 悬停任何图标看说明）", font=f12, fill=MUTED)

    # ================= 底部物品栏（可增减）=================
    d.rectangle((0, 600, W-1, H-1), fill=(222, 216, 201), outline=INK, width=2)
    # 背包（2×2 起步，可扩容）
    d.text((20, 610), "背包", font=f14, fill=INK)
    for gy in range(2):
        for gx in range(2):
            x0 = 64+gx*44; y0 = 606+gy*44
            d.rectangle((x0, y0, x0+38, y0+38), fill=CELL, outline=INK, width=2)
    d.text((64, 694), "2×2 · 商城可扩容", font=f12, fill=MUTED)
    # 行为池（可增减：抽取+/清除-）
    d.text((200, 610), "行为池", font=f14, fill=INK)
    pool = [("听", NAVY),("作", NAVY),("笔", NAVY),("晨", NAVY),("睡", NAVY),("闹", RED),("神", RED)]
    for k, (ch, col) in enumerate(pool):
        x0 = 252+k*50
        d.rounded_rectangle((x0, 604, x0+44, 652), radius=8, fill=BEH, outline=INK, width=2)
        center(d, (x0, 604, x0+44, 652), ch, f16, INK)
    d.rounded_rectangle((252+7*50, 604, 252+7*50+44, 652), radius=8, fill=(249,240,212), outline=INK, width=2)
    center(d, (252+7*50, 604, 252+7*50+44, 652), "＋抽", f13, INK)
    d.text((252, 694), "12 张上限 · 免费抽取×1/周 · 负向可清除", font=f12, fill=MUTED)
    # 消耗品快捷
    d.text((640, 610), "消耗品", font=f14, fill=INK)
    cons = [("贴", 2), ("摇", 2), ("能", 1), ("检", 0), ("冲", 1)]
    for k, (ch, n) in enumerate(cons):
        x0 = 700+k*46
        d.rounded_rectangle((x0, 604, x0+40, 648), radius=8, fill=CELL, outline=INK, width=2)
        center(d, (x0, 604, x0+40, 648), ch, f14, INK)
        d.text((x0+26, 630), str(n), font=f12, fill=RED)
    # 商城/技能面板
    for i, name in enumerate(["商城", "技能面板"]):
        x0 = 950+i*88
        d.rounded_rectangle((x0, 604, x0+80, 648), radius=8, fill=(210,205,192), outline=INK, width=2)
        center(d, (x0, 604, x0+80, 648), name, f13, INK)
    # 主 CTA
    d.rounded_rectangle((1058, 604, 1136, 660), radius=10, fill=NAVY, outline=INK, width=2)
    center(d, (1058, 604, 1136, 660), "重摇", f18, (247,242,230))
    d.rounded_rectangle((1152, 600, 1258, 664), radius=12, fill=RED, outline=INK, width=2)
    center(d, (1152, 600, 1258, 664), "结算本周", f18, (255,253,248))

    # ================= 演出带（琥珀浮层，右下角示意）=================
    ov = Image.new("RGBA", (W, H), (0,0,0,0))
    do = ImageDraw.Draw(ov)
    do.rounded_rectangle((560, 590, 1256, 700), radius=12, fill=(240, 208, 160, 210), outline=(37,33,26,255), width=3)
    img_r = img.convert("RGBA"); img_r.alpha_composite(ov)
    fin = img_r.convert("RGB"); df = ImageDraw.Draw(fin)
    df.text((578, 600), "演出带 · 结算时刻浮现（可跳过·不阻塞）", font=f12, fill=(120,90,50))
    df.text((578, 628), "💢 「课间打闹」纠缠 2/4——再犯 2 次将固化「浮躁」", font=f14, fill=(60,40,20))
    df.text((578, 656), "[ 点击跳过 ]", font=f12, fill=(120,90,50))

    out = "原型/生图/主界面定案_v7_1280x720.png"
    fin.save(out)
    print("OK", out)

if __name__ == "__main__":
    main()
