# -*- coding: utf-8 -*-
"""小剧场生图批(2026-12-30):theater 场景 10 张,5 张 sprite sheet。

铁律:
- key 永不硬编码:运行时从 key md 解析(--key-md,agnes 段围栏块内 sk- 行)
- 403 = 风控熔断,立即 sys.exit 停全部 agnes 重试
- 单场景 ≤3 掷,3 掷不过换 prompt 路线(人工改 SCENES 再跑 --only)
- 总掷数 ≤40 硬门
- 产物:原型/生图/theater_20261230/<id>_r<掷数>.png
"""
import sys, io, base64, time, argparse
from pathlib import Path

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")

import requests

API = "https://api.agnes-ai.cn/v1/images/generations"
BUDGET = 40
SPENT = 0

STYLE = (
    "retro pixel art game illustration, Kairosoft style cute chibi pixel art, "
    "warm heartwarming school life mood, soft warm palette of cream, beige, "
    "warm wood brown, sage green chalkboard and dusty teal, soft pastel shading, "
    "hand-drawn storybook diary texture, clean crisp pixel clusters, "
    "cozy nostalgic atmosphere, no text, no letters, no watermark"
)

# kind: static(1024 方图) / sheet(竖排 rows 行=帧)
# 注意 sheet prompt:同构图微差条带,条带间无间隙无分隔线,零文字(黑板 empty clean)
SCENES = [
    {"id": "classroom_listen", "kind": "static", "prompt":
     "wide cozy classroom interior, many cute pupils in white shirts with small red "
     "neckerchiefs sitting at wooden desks facing a big empty clean green chalkboard, "
     "a kind teacher standing beside the wooden podium, morning sunlight through big "
     "windows, potted plants and a round wall clock, warm wooden floor, " + STYLE},
    {"id": "classroom_exam", "kind": "static", "prompt":
     "quiet classroom during an exam, cute pupils in white shirts with red neckerchiefs "
     "writing carefully at wooden desks, a strict but kind teacher standing beside the "
     "podium watching over them, blank white exam papers on every desk, big empty clean "
     "green chalkboard, soft daylight through windows, focused silent mood, " + STYLE},
    {"id": "gate_dusk", "kind": "static", "prompt":
     "classroom at golden sunset before going home, cute pupils packing their "
     "schoolbags at wooden desks, orange evening glow through big windows, a few "
     "chairs tilted, school gate visible far away through the door, warm relaxed "
     "end-of-day mood, " + STYLE},
    {"id": "evening_study", "kind": "static", "prompt":
     "classroom self-study session at night, cute pupils in white shirts quietly "
     "reading at wooden desks, small warm desk lamps glowing softly, deep blue night "
     "city visible through big windows, cozy pools of warm lamplight on the desks, "
     "empty clean green chalkboard, calm focused mood, " + STYLE},
    {"id": "prize_award", "kind": "static", "prompt":
     "classroom award ceremony, one proud happy pupil standing at the wooden podium "
     "holding up a blank golden certificate, friendly teacher applauding, classmates "
     "clapping and cheering at their desks, red paper flowers and small blank bunting "
     "flags as decoration, bright cheerful mood, " + STYLE},
    {"id": "chalk_dust", "kind": "sheet", "rows": 5, "prompt":
     "vertical sprite sheet made of exactly 5 stacked horizontal animation frames, "
     "every strip shows the identical wide cozy classroom scene: pupils in white "
     "shirts with red neckerchiefs at wooden desks facing an empty clean green "
     "chalkboard, a teacher pointing at the board with a wooden pointer, subtle "
     "differences between the strips only: white chalk dust particles drifting and "
     "floating in the air near the blackboard, pupils' heads tilting slightly, "
     "window curtains swaying gently, same composition same characters same camera "
     "in every strip, strips touch each other with no gaps and no divider lines, " + STYLE},
    {"id": "rain_window", "kind": "sheet", "rows": 5, "prompt":
     "vertical sprite sheet made of exactly 5 stacked horizontal animation frames, "
     "every strip shows the identical cozy classroom scene on a rainy day: pupils at "
     "wooden desks looking toward big windows, raindrops sliding down the window "
     "glass, grey blue rainy daylight, a folded umbrella leaning by the door, subtle "
     "differences between the strips only: raindrops moving down the glass, curtains "
     "swaying gently, one pupil resting chin on hand, same composition same "
     "characters same camera in every strip, strips touch each other with no gaps "
     "and no divider lines, " + STYLE},
    {"id": "sports_day", "kind": "sheet", "rows": 5, "prompt":
     "vertical sprite sheet made of exactly 5 stacked horizontal animation frames, "
     "every strip shows the identical school sports day playground scene: cute pupils "
     "running on a red running track, classmates cheering along the field edge, red "
     "and white triangle pennant flags strung on poles, blue sky with soft clouds, "
     "subtle differences between the strips only: pennant flags waving in the wind, "
     "runners swinging arms and legs mid-run, cheering arms raised differently, same "
     "composition same characters same camera in every strip, strips touch each "
     "other with no gaps and no divider lines, " + STYLE},
    {"id": "festival_stage", "kind": "sheet", "rows": 5, "prompt":
     "vertical sprite sheet made of exactly 5 stacked horizontal animation frames, "
     "every strip shows the identical school festival stage scene: cute pupils "
     "singing on a wooden stage with a red curtain, colorful blank paper streamers "
     "and bunting hanging above, audience of pupils watching from below, subtle "
     "differences between the strips only: streamers fluttering, curtain swaying "
     "slightly, singers swaying side to side, audience bobbing gently, same "
     "composition same characters same camera in every strip, strips touch each "
     "other with no gaps and no divider lines, " + STYLE},
    {"id": "evening_lamp", "kind": "sheet", "rows": 5, "prompt":
     "vertical sprite sheet made of exactly 5 stacked horizontal animation frames, "
     "every strip shows the identical night self-study classroom scene: cute pupils "
     "reading at wooden desks under small warm desk lamps, deep blue night outside "
     "big windows, subtle differences between the strips only: lamp glow gently "
     "pulsing brighter and softer, pupils' heads nodding slightly while reading, "
     "page corners lifting, same composition same characters same camera in every "
     "strip, strips touch each other with no gaps and no divider lines, " + STYLE},
]


def parse_agnes_keys(md: Path):
    """agnes 段(### agnes)第一个围栏块内的 sk- 行。灵耀 key 在别的段,不跨站混用。"""
    in_agnes = False
    fence_open = False
    keys = []
    for ln in md.read_text(encoding="utf-8").splitlines():
        s = ln.strip()
        if s.startswith("### "):
            if keys:            # 已拿到 agnes 块,遇到下一节即收工
                break
            in_agnes = s[4:].strip().lower().startswith("agnes")
            continue
        if not in_agnes:
            continue
        if s.startswith("```"):
            if not fence_open:
                fence_open = True
            else:
                break           # agnes 段围栏闭合
            continue
        if fence_open and s.startswith("sk-"):
            keys.append(s)
    return keys


def gen_one(prompt: str, keys: list, rot: int) -> bytes:
    """单掷。成功返回图片字节;403 熔断 sys.exit;可重试错误换 key 退避。"""
    global SPENT
    models = ["agnes-image-2.5-flash", "agnes-image-2.1-flash"]
    for m in models:
        for attempt in range(2):
            if SPENT >= BUDGET:
                print(f"[BUDGET] 已掷 {SPENT} ≥ {BUDGET},熔断停批")
                sys.exit(3)
            key = keys[(rot + attempt) % len(keys)]
            SPENT += 1
            t0 = time.time()
            try:
                r = requests.post(
                    API,
                    headers={"Authorization": "Bearer " + key,
                             "Content-Type": "application/json"},
                    json={"model": m, "prompt": prompt, "size": "1024x1024", "n": 1},
                    timeout=180)
            except requests.RequestException as e:
                print(f"  掷{SPENT} {m} 网络异常 {e.__class__.__name__},退避 8s")
                time.sleep(8)
                continue
            if r.status_code == 403:
                print(f"[403] 风控熔断!掷数 {SPENT}。立即停全部 agnes 重试。")
                sys.exit(2)
            if r.status_code == 200:
                d = r.json()["data"][0]
                b64 = d.get("b64_json")
                if not b64 and d.get("url"):
                    img = requests.get(d["url"], timeout=120).content
                    b64 = base64.b64encode(img).decode()
                print(f"  掷{SPENT} {m} OK {time.time()-t0:.1f}s")
                return base64.b64decode(b64)
            print(f"  掷{SPENT} {m} HTTP {r.status_code}: {r.text[:120]}")
            time.sleep(6)
    raise RuntimeError("全模型全 key 重试仍失败")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--key-md", required=True, help="key md 路径(key 不入库)")
    ap.add_argument("--out", default="原型/生图/theater_20261230")
    ap.add_argument("--only", default=None, help="只跑指定场景 id")
    args = ap.parse_args()

    keys = parse_agnes_keys(Path(args.key_md))
    if not keys:
        print("FAIL key md 未解析出 agnes key")
        sys.exit(1)
    print(f"agnes keys: {len(keys)} 把轮换")

    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)

    scenes = [s for s in SCENES if args.only in (None, s["id"])]
    for s in scenes:
        # 找已有产物(如存在则跳过,支持断点续跑)
        done = sorted(out.glob(s["id"] + "_r*.png"))
        if done:
            print(f"[SKIP] {s['id']} 已有 {done[0].name}")
            continue
        print(f"[GEN ] {s['id']} ({s['kind']}{', rows=%d' % s['rows'] if s['kind']=='sheet' else ''})")
        try:
            png = gen_one(s["prompt"], keys, rot=SCENES.index(s))
        except RuntimeError as e:
            print(f"[FAIL] {s['id']} 3 掷不过:{e};换 prompt 路线或跳过记报告")
            continue
        (out / f"{s['id']}_r1.png").write_bytes(png)
        print(f"[OK  ] {s['id']}_r1.png")

    print(f"[DONE] 本轮总掷数 {SPENT}/{BUDGET}")


if __name__ == "__main__":
    main()
