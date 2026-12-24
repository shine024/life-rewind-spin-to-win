# -*- coding: utf-8 -*-
# 临时脚本：灵耀 gpt-6.2-sol 挂「资深游戏美术总监」人设，产出主界面设计
# 渠道：https://api.lingyaoai.com/v1/chat/completions，key 读 key/灵耀codexAPI.txt 第 2 行（不降智组）
# 惯例：长输出必须 stream=True + Accept: text/event-stream（生图方法渠道key汇总 §3.5）
import io
import json
import sys
import urllib.request

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")

API = "https://api.lingyaoai.com/v1/chat/completions"
KEY_FILE = "key/灵耀codexAPI.txt"
OUT = "原型/美术总监_主界面设计.md"
MODEL = "gpt-6.2-sol"

PROMPT = """你是一位有 15 年经验的资深游戏美术总监。你的品味由作品说话：像素模拟经营（开罗系）、像素 RPG（星露谷系）、以及你自己主导过的 Steam 独立爆款。你从不接"填表式需求"，只接"值得做的题"。

这个项目，我认为值得你出手：

《重开人生：转盘逆袭》——一个社畜加班猝死后，因"地府 KPI 告急"被判官私改生死簿，绑定一台毒舌督导仪，从小学一年级重开人生卷到高考的转盘构筑游戏。

它有意思的地方在于反差：题材是十二年中国式成长（课表、考试、小升初、选科、高考），但叙事的底色是地府官僚主义的黑色幽默（判官、KPI、怨念、毒舌系统）。玩家是 25-40 岁被社会毒打过的成年人，他们玩这个游戏不是怀旧，是**用上帝视角重写自己的人生**。所以这个 UI 不是"可爱学习软件"，它应该是一份**阴间的人生督导仪表盘**——温暖怀旧的学生时代质感，被冷冰冰的地府系统集成界面所"监控"。这个反差就是我们的美术主张，你有权定义得更好。

玩法核心一句话：摇盘（5×5 棋盘落位）→ 结算一周（经验/属性/积分）→ 考试兑现 → 升学选校 → 直至高考结局。构筑深度在背包装备 + 学习方法 + 习惯养成，爽点在邻接加成的即时反馈和"逆袭"的成长曲线。

你要设计的是主界面（游戏 90% 时间的家）。平台 Godot 4.5，PC 1280×720 主战场，390×844 竖屏必须活。

在你动笔前，已知的事实（不是需求，是现实）：
- 中央的 5×5 棋盘几何是铁的：中央 3×3 是课时/玩耍格，外圈 12 格落行为卡（与相邻课时产生加成，邻接关系必须被"看见"），四角 4 格是学习方法槽。棋盘是玩法的物理本体，不能缩到看不清邻接。
- 布局骨架经过概念图验证：顶栏属性 → 左棋盘 → 右任务/台词 → 底部背包。你可以继承，也可以推翻，推翻请给出更站得住的理由。
- 手账纸质 + 像素小人的方向已定（米黄纸底 #f3eee2、墨色 #25211a、砖红 #c9403a、墨蓝 #223b5e、金 #b9831f 一族是冻结的品牌基础色），但你可以在它之上定义自己的层。
- 结算的反馈分级已有设计：加成 ≥1.0 ❗ / ≥2.0 ‼️ / ≥3.0 💥，小剧场不阻塞主流程。
- 我（制作人）心里有个没想清楚的疑问：要不要给"演出"一个专属窗口？习惯点亮、负面固化这些叙事时刻现在挤在日志里。我想要你的判断，不是顺从。

交付一份美术总监水准的主界面设计文档。怎么组织章节、先讲什么后讲什么、用什么形式表达（ASCII 图、注记、清单，你自己定），全部由你的专业判断决定。我只要求：
1. 开篇先给设计定调和观点——你要让团队第一页就读懂"我们在做什么样的游戏"。
2. 布局落到具体像素数字，组件落到状态，Godot 开发能照着搭。
3. 结尾回答我那个演出窗口的疑问，外加你自己最想加的 3-5 个东西（每个一段话：是什么、放哪、为什么值得，不展开规格）。

像和团队开第一次设计会那样写，不要像填表。"""


def read_key():
    with open(KEY_FILE, encoding="utf-8") as f:
        lines = f.read().splitlines()
    key = lines[1].strip()  # 第 2 行 = 不降智组
    assert key.startswith("sk-"), "第 2 行不是 sk- key"
    return key


def main():
    key = read_key()
    body = {
        "model": MODEL,
        "max_tokens": 16000,
        "temperature": 0.6,
        "stream": True,
        "messages": [{"role": "user", "content": PROMPT}],
    }
    req = urllib.request.Request(
        API,
        data=json.dumps(body).encode("utf-8"),
        headers={
            "Authorization": "Bearer " + key,
            "Content-Type": "application/json",
            "Accept": "text/event-stream",
        },
        method="POST",
    )
    full = []
    n = 0
    with urllib.request.urlopen(req, timeout=600) as resp:
        for raw in resp:
            line = raw.decode("utf-8").strip()
            if not line.startswith("data:"):
                continue
            payload = line[5:].strip()
            if payload == "[DONE]":
                break
            try:
                d = json.loads(payload)
            except Exception:
                continue
            choices = d.get("choices") or []
            if not choices:
                continue  # 空 choices 帧（网络抖动/usage 帧）直接跳过
            delta = choices[0].get("delta") or {}
            piece = delta.get("content") or ""
            if piece:
                full.append(piece)
                n += len(piece)
                if n % 4000 < len(piece):
                    print("... 已收 %d 字" % n)
    text = "".join(full)
    with open(OUT, "w", encoding="utf-8") as f:
        f.write(text)
    print("完成：共 %d 字 → %s" % (len(text), OUT))


if __name__ == "__main__":
    main()
