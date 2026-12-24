# -*- coding: utf-8 -*-
# 临时脚本：布局底稿 i2i 上材质（灵耀 gpt-image-2.6，images/edits JSON body）
# 底稿：原型/生图/布局底稿_1280x720.png（结构锁死）；模型负责像素化+纸感+氛围
import io
import json
import sys
import base64
import urllib.request

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")

API = "https://api.lingyaoai.com/v1/images/edits"
KEY_FILE = "key/灵耀codexAPI.txt"
BASE = "原型/生图/布局底稿_1280x720.png"
OUT = "原型/生图/主界面_i2i_r1.png"
MODEL = "gpt-image-2.6"

PROMPT = (
    "保持这张游戏主界面布局的每一个区域、每一块网格、每一条分割线的位置完全不变，"
    "把它渲染成精致的像素艺术游戏界面成品："
    "整体是「被地府官僚机构接管的学生时代桌面」风格——温暖的怀旧米黄作业纸纹理，"
    "配冷灰蓝的行政督导终端元素。"
    "顶栏渲染成冷灰蓝行政打印表格：等宽字体指标、一枚砖红色印章、磨砂金属质感与纸面交界。"
    "左侧 5×5 棋盘：中央课时格是米白课表纸张+铅笔手绘课本图标，玩耍格浅砖红带小物涂鸦，"
    "外圈行为格像贴上去的厚卡纸便签带墨色描边和订书钉，"
    "行为格与课时格之间用红蓝圆珠笔批注线连接并写小号加成数字，四角方法格是墨蓝底金边印章徽记。"
    "右侧督导台：工单卡是打印表格纸带红色批示线与编号章，台词气泡是墨蓝边圆角框内白纸，"
    "日志区是作业纸横线条纹。"
    "底部抽屉渲染成真实课桌木抽屉拉开的效果，里面像素小物件：错题本、2B铅笔、台灯、运动球。"
    "演出带保持琥珀色半透明，内部画一个像素小学生在书桌前被暖光照亮的瞬间。"
    "全部图标与插画用统一像素艺术风格绘制，色板：米黄 #f3eee2、墨色 #25211a、砖红 #c9403a、"
    "墨蓝 #223b5e、金 #b9831f；中文文字保持清晰可读；整体像一张被认真批改过的作业本"
)


def read_key():
    with open(KEY_FILE, encoding="utf-8") as f:
        lines = f.read().splitlines()
    key = lines[8].strip()
    assert key.startswith("sk-")
    return key


def main():
    from PIL import Image
    key = read_key()
    im = Image.open(BASE)
    im.thumbnail((1024, 1024))
    import io as _io
    buf = _io.BytesIO()
    im.convert("RGB").save(buf, format="JPEG", quality=88)
    b64 = base64.b64encode(buf.getvalue()).decode()
    print("底稿 b64 %d bytes" % len(b64))
    payload = {"model": MODEL, "prompt": PROMPT, "image": b64, "mode": "RGB", "size": "1536x1024", "n": 1}
    req = urllib.request.Request(
        API, data=json.dumps(payload).encode("utf-8"),
        headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=300) as resp:
        data = json.loads(resp.read().decode("utf-8"))
    item = data["data"][0]
    if item.get("b64_json"):
        img = base64.b64decode(item["b64_json"])
        with open(OUT, "wb") as f:
            f.write(img)
        print("OK %s (%d bytes)" % (OUT, len(img)))
    elif item.get("url"):
        with urllib.request.urlopen(item["url"], timeout=180) as r:
            img = r.read()
        with open(OUT, "wb") as f:
            f.write(img)
        print("OK %s via url (%d bytes)" % (OUT, len(img)))
    else:
        print("no image:", json.dumps(data)[:300])


if __name__ == "__main__":
    main()
