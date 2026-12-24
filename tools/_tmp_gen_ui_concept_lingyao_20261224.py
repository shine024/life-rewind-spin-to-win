# -*- coding: utf-8 -*-
# 临时脚本：主界面概念图 t2i（灵耀 gpt-image-2）
# 渠道：https://api.lingyaoai.com/v1，key 读 key/灵耀codexAPI.txt 第 9 行（生图组）
# 配方来源：key/生图方法渠道key汇总_20261224.md §3.4（JSON body / mode=RGB；t2i 无参考图场景）
import io
import json
import sys
import base64
import urllib.request

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")

API = "https://api.lingyaoai.com/v1/images/generations"
KEY_FILE = "key/灵耀codexAPI.txt"
OUT_DIR = "原型/生图"
MODELS = ["gpt-image-2", "qwen-image"]  # 主模型 + 同站备选
SIZE = "1536x1024"

PROMPT = (
    "横屏像素风模拟养成游戏主界面高保真概念设计图，16:9 电脑屏幕布局："
    "米黄色手账纸质纹理背景带浅棕细格纹，画面中央偏左是醒目的 5×5 大转盘网格棋盘，"
    "中央 3×3 九个格子显示学科课本图标（语文书、数学符号、英语字母、体育），"
    "外圈十二个格子竖立着彩色行为卡牌，棋盘四个角落是发亮的学习方法卡；"
    "屏幕顶部一条深色横栏显示五条彩色属性进度条（体力红色、脑力蓝色、心情绿色、压力黄色、效率紫色）和金币积分数字；"
    "转盘右侧竖排面板显示本周任务卡片与习惯技能列表，每项带小像素图标；"
    "屏幕底部横条显示背包装备网格，格子里放着书籍、运动器材、台灯等像素图标，旁边有红金色商城按钮；"
    "界面左上角一个像素小机器人头像配白色对话气泡；"
    "整体精致像素艺术风格，UI 工整清晰层次分明，暖色纸张底配砖红与墨蓝点缀，中文大字标签清晰可读，游戏界面设计作品"
)


def read_key():
    with open(KEY_FILE, encoding="utf-8") as f:
        lines = f.read().splitlines()
    key = lines[8].strip()  # 惯例：第 9 行 = 灵耀生图组
    assert key.startswith("sk-"), "第 9 行不是 sk- key：" + key[:10]
    return key


def gen_one(key, prompt, size):
    payload = {"model": MODEL, "prompt": prompt, "mode": "RGB", "size": size, "n": 1}
    req = urllib.request.Request(
        API,
        data=json.dumps(payload).encode("utf-8"),
        headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=300) as resp:
        data = json.loads(resp.read().decode("utf-8"))
    item = data["data"][0]
    if item.get("b64_json"):
        return base64.b64decode(item["b64_json"]), "b64"
    if item.get("url"):
        with urllib.request.urlopen(item["url"], timeout=180) as r2:
            return r2.read(), "url"
    raise RuntimeError("返回里没有图：" + json.dumps(data)[:300])


def main():
    import os
    key = read_key()
    os.makedirs(OUT_DIR, exist_ok=True)
    ok = 0
    rolls = 2
    for r in range(1, rolls + 1):
        try:
            img, src = gen_one(key, PROMPT, SIZE)
            path = "%s/主界面概念图_r%d.png" % (OUT_DIR, r)
            with open(path, "wb") as f:
                f.write(img)
            print("OK r%d %s (%s) %d bytes" % (r, path, src, len(img)))
            ok += 1
        except urllib.error.HTTPError as e:
            print("HTTP %d" % e.code)
            try:
                print(e.read().decode("utf-8")[:400])
            except Exception:
                pass
        except Exception as e:
            print("FAIL r%d: %s" % (r, e))
    print("完成 %d/%d" % (ok, rolls))


if __name__ == "__main__":
    main()
