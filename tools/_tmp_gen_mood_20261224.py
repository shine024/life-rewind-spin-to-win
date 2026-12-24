# -*- coding: utf-8 -*-
# 临时脚本：主界面氛围图 t2i（gpt-image-2.6，按美术总监设计语言）
# 渠道：https://api.lingyaoai.com/v1，key 读 key/灵耀codexAPI.txt 第 9 行（灵耀生图组）
import io
import json
import sys
import base64
import urllib.request

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")

API = "https://api.lingyaoai.com/v1/images/generations"
KEY_FILE = "key/灵耀codexAPI.txt"
OUT_DIR = "原型/生图"
MODEL = "gpt-image-2.6"
SIZE = "1536x1024"

PROMPT = (
    "横屏像素艺术游戏主界面氛围概念图，16:9。核心创意：「被地府官僚机构接管的学生时代桌面」——"
    "温暖怀旧的学生作业本质感，被一套冷冰冰的地府督导系统界面所监控，黑色幽默反差感。"
    "米黄色旧作业纸纹理背景，浅棕色细横线，边缘有折角与磨损。"
    "中央偏左是 5×5 棋盘转盘：中央九格是米白课表纸张质感的课时格子（课本、铅笔、小物图标），"
    "外圈十二格是竖立的卡片，深墨色描边，格子之间有红蓝圆珠笔划出的批注连接线与加成数字批注，"
    "四角四格是墨蓝色印章风格的方法槽。"
    "顶栏是一条冷灰蓝色的督导终端横幅：等宽字体的地府 KPI 指标、档案编号、进度条像打印的行政表格，"
    "盖着一枚砖红色印章。"
    "右侧是督导台：一张地府工单样式的任务卡（红色批示线、编号）、一个墨蓝色对话框里的毒舌判官台词、"
    "小判官像素头像。"
    "棋盘与右栏之间浮着一条半透明的「演出带」：里面正在演出习惯点亮的瞬间——"
    "像素小人书桌前突然被一道暖光照亮，身旁浮起手绘风格图标。"
    "底部是课桌抽屉样式的背包栏：拉开抽屉露出橡皮、错题本、台灯、运动器材等像素小物件。"
    "整体：精致像素艺术，像被认真批改过的作业本与冷酷行政系统的融合，"
    "砖红与墨蓝点缀在暖纸底上，暖光小面积出现，不阴森不可爱，冷静而幽默的成人气质，氛围感优先于 UI 精确性"
)

ALT_PROMPT = (
    "横屏像素艺术游戏主界面氛围图，16:9。主题：「阴间人生督导仪表盘」——怀旧中国学生课桌场景被地府行政系统接管。"
    "整体像一张铺开的旧作业纸与打印表格的拼贴：米黄纸底、红蓝圆珠笔批注、印刷体行政编号、砖红印章。"
    "画面主体是一台「督导仪」：屏幕外壳像老式办公设备与作业本结合，屏幕里是 5×5 转盘棋盘界面，"
    "格子温暖像课表，卡片冷峻像行政工单，格子间有清晰的批注连线。"
    "屏幕上方一条窄横幅像行政打印单：地府 KPI 指标、怨念数值、档案编号 R-2049-0317，末尾盖红章「已记录」。"
    "屏幕右侧浮着判官的毒舌对话框与本周工单卡。"
    "屏幕中央叠加演出瞬间：像素小学生在书桌前点亮一个新习惯，暖金色光效从格子升起，"
    "背后隐约一个巨大的判官影子在批阅卷宗。"
    "前景是课桌桌面：错题本、2B铅笔、旧准考证、橡皮、台灯。"
    "氛围：温暖怀旧与冷面官僚的反差幽默，成年人逆袭的爽感，精致像素风，"
    "暖纸色为主，墨蓝与砖红点缀，一处暖光焦点，氛围优先于界面精确"
)


def read_key():
    with open(KEY_FILE, encoding="utf-8") as f:
        lines = f.read().splitlines()
    key = lines[8].strip()
    assert key.startswith("sk-")
    return key


def gen_one(key, prompt, size):
    body = json.dumps({"model": MODEL, "prompt": prompt, "size": size, "n": 1}).encode("utf-8")
    req = urllib.request.Request(
        API, data=body,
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
    raise RuntimeError("no image in response")


def main():
    import os
    key = read_key()
    os.makedirs(OUT_DIR, exist_ok=True)
    jobs = [("氛围图A_督导仪表盘", PROMPT), ("氛围图B_判官影下点亮", ALT_PROMPT)]
    for name, prompt in jobs:
        try:
            img, src = gen_one(key, prompt, SIZE)
            path = "%s/%s.png" % (OUT_DIR, name)
            with open(path, "wb") as f:
                f.write(img)
            print("OK %s (%s) %d bytes" % (path, src, len(img)))
        except urllib.error.HTTPError as e:
            print("HTTP %d on %s" % (e.code, name))
            try:
                print(e.read().decode("utf-8")[:300])
            except Exception:
                pass
        except Exception as e:
            print("FAIL %s: %s" % (name, e))


if __name__ == "__main__":
    main()
