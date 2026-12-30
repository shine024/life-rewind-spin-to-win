# -*- coding: utf-8 -*-
"""小剧场批 i2i 去烤字(2026-12-30):零文字铁律修复。

配方(key md §3.2):同端点 generations,参考图走 extra_body.image 数组;
顶层 image 字段会静默退化成 t2i——必须 extra_body.image。
成功标志:返回 URL 含 /i2i/;不含=退化,重发。
403 熔断 sys.exit。key 运行时从 md 解析,永不入库。
"""
import sys, io, base64, time, argparse
from pathlib import Path

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")

import requests

API = "https://api.agnes-ai.cn/v1/images/generations"
BUDGET = 40
SPENT = 0

PROMPT_DEDUB = (
    "pixel art image editing task: erase every letter, word, character, number, "
    "handwriting line and text from this image; all wall posters, papers, "
    "certificates, chalkboard surfaces and book pages must become completely blank "
    "and clean; keep the exact same composition, same characters, same colors, "
    "same lighting and the same retro pixel art style, change nothing else"
)


def parse_agnes_keys(md: Path):
    in_agnes = False
    fence_open = False
    keys = []
    for ln in md.read_text(encoding="utf-8").splitlines():
        s = ln.strip()
        if s.startswith("### "):
            if keys:
                break
            in_agnes = s[4:].strip().lower().startswith("agnes")
            continue
        if not in_agnes:
            continue
        if s.startswith("```"):
            if not fence_open:
                fence_open = True
            else:
                break
            continue
        if fence_open and s.startswith("sk-"):
            keys.append(s)
    return keys


def i2i_dedub(png_path: Path, keys: list, rot: int) -> bytes:
    global SPENT
    src = base64.b64encode(png_path.read_bytes()).decode()
    for attempt in range(4):
        if SPENT >= BUDGET:
            print(f"[BUDGET] 已掷 {SPENT} ≥ {BUDGET}")
            sys.exit(3)
        key = keys[(rot + attempt) % len(keys)]
        SPENT += 1
        try:
            r = requests.post(
                API,
                headers={"Authorization": "Bearer " + key,
                         "Content-Type": "application/json"},
                json={"model": "agnes-image-2.1-flash",
                      "prompt": PROMPT_DEDUB, "size": "1024x1024", "n": 1,
                      "extra_body": {"image": ["data:image/png;base64," + src],
                                     "response_format": "b64_json"}},
                timeout=180)
        except requests.RequestException as e:
            print(f"  掷{SPENT} 网络异常 {e.__class__.__name__},退避 8s")
            time.sleep(8)
            continue
        if r.status_code == 403:
            print(f"[403] 风控熔断!掷数 {SPENT}。立即停全部重试。")
            sys.exit(2)
        if r.status_code != 200:
            print(f"  掷{SPENT} HTTP {r.status_code}: {r.text[:120]}")
            time.sleep(6)
            continue
        d = r.json()["data"][0]
        url = d.get("url", "")
        b64 = d.get("b64_json")
        if url and "/i2i/" not in url:
            print(f"  掷{SPENT} 退化成 t2i(url 无 /i2i/),重发")
            continue
        if not b64 and url:
            b64 = base64.b64encode(requests.get(url, timeout=120).content).decode()
        print(f"  掷{SPENT} i2i OK {'(/i2i/ 确认)' if '/i2i/' in url else '(b64 直返)'}")
        return base64.b64decode(b64)
    raise RuntimeError("i2i 4 掷未成功")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--key-md", required=True)
    ap.add_argument("images", nargs="+", help="待去字 png(覆盖回原名)")
    args = ap.parse_args()

    keys = parse_agnes_keys(Path(args.key_md))
    if not keys:
        print("FAIL key md 未解析出 agnes key")
        sys.exit(1)
    print(f"agnes keys: {len(keys)} 把轮换")

    for i, p in enumerate(args.images):
        p = Path(p)
        out = p.with_name(p.stem + "_dedub.png")
        print(f"[I2I] {p.name}")
        try:
            png = i2i_dedub(p, keys, rot=i)
        except RuntimeError as e:
            print(f"[FAIL] {p.name}: {e}")
            continue
        out.write_bytes(png)
        print(f"[OK  ] {out.name}")

    print(f"[DONE] 本轮总掷数 {SPENT}/40(批次)")


if __name__ == "__main__":
    main()
