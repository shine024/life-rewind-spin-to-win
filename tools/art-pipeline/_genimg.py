# -*- coding: utf-8 -*-
"""试产生图脚本:灵耀 gpt-image-2.6-sunburst 直连 + 品红底 chroma-key + alpha QA。
key 从制作人 key 目录读(不硬编码)。用法:
  python _genimg.py icon <out_png> "<prompt>"
  python _genimg.py bg <out_png> "<prompt>"
  python _genimg.py key <out_png> "<prompt>" <ref_png>   # i2i 参考(TheaterStageRef 引导)
"""
import io, sys, json, base64, urllib.request, os
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')
from PIL import Image

KEYFILE = r'F:/godot fair duet/create/Life Rewind Spin to Win/key/灵耀codexAPI.txt'
API = 'https://api.lingyaoai.com/v1/images/generations'
MODEL = 'gpt-image-2.6-sunburst'


def read_key():
    keys = [l.strip() for l in io.open(KEYFILE, encoding='utf-8').read().splitlines()
            if l.strip().startswith('sk-')]
    return keys[2]  # 行9「灵耀生图」组


def gen(prompt, size='1024x1024', quality='low'):
    key = read_key()
    payload = {'model': MODEL, 'prompt': prompt, 'n': 1, 'size': size, 'quality': quality}
    req = urllib.request.Request(API, data=json.dumps(payload).encode(),
        headers={'Authorization': 'Bearer ' + key, 'Content-Type': 'application/json'})
    with urllib.request.urlopen(req, timeout=300) as r:
        body = json.loads(r.read().decode())
    item = body['data'][0]
    if item.get('b64_json'):
        return base64.b64decode(item['b64_json']), body.get('usage')
    if item.get('url'):
        with urllib.request.urlopen(item['url'], timeout=120) as r:
            return r.read(), body.get('usage')
    raise RuntimeError('no image in response: ' + json.dumps(body)[:200])


# ---------- 品红 chroma-key ----------
def chroma_key(src_bytes, out_png):
    im = Image.open(io.BytesIO(src_bytes)).convert('RGB')
    w, h = im.size
    px = im.load()
    # alpha mask
    alpha = Image.new('L', (w, h), 255)
    ap = alpha.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            mn = min(r, b)
            if r > 120 and b > 120 and g < mn * 0.60:
                ap[x, y] = 0          # 纯品红底
            elif r > 150 and b > 150 and g < mn * 0.85:
                ap[x, y] = 90         # 边缘过渡带
    # mask 收 1px(去品红描边残留):任何 4 邻有 0 的 255 像素降为 120
    shrink = alpha.copy()
    sp = shrink.load()
    for y in range(h):
        for x in range(w):
            if ap[x, y] == 255:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and ap[nx, ny] == 0:
                        sp[x, y] = 100
                        break
    alpha = shrink
    # despill:品红染的保留像素把 R/B 往 G 拉平(变中性灰),去品红镶边
    out = im.convert('RGBA')
    op = out.load()
    for y in range(h):
        for x in range(w):
            a = alpha.load()[x, y] if False else None
        break
    ap = alpha.load()
    for y in range(h):
        for x in range(w):
            r, g, b, _ = op[x, y]
            if ap[x, y] > 0 and r > 130 and b > 130 and g < min(r, b) * 0.92:
                m = (r + b) // 2
                g2 = max(g, (g + m) // 2)
                op[x, y] = (r, g2, b, ap[x, y])
            else:
                op[x, y] = (r, g, b, ap[x, y])
    out.putalpha(alpha)
    out.save(out_png)
    return out


def qa(png_path):
    """alpha QA:透明占比/半透明破洞/品红残留。返回 dict。"""
    im = Image.open(png_path).convert('RGBA')
    w, h = im.size
    px = im.load()
    total = transparent = semi = residue = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            total += 1
            if a == 0:
                transparent += 1
            elif a < 250:
                semi += 1
                if r > 120 and b > 120 and g < min(r, b) * 0.75:
                    residue += 1
            else:
                if r > 150 and b > 150 and g < min(r, b) * 0.60:
                    residue += 1
    return {'size': [w, h], 'transparent_pct': round(100 * transparent / total, 1),
            'semi_px': semi, 'magenta_residue_px': residue}


if __name__ == '__main__':
    mode, out, prompt = sys.argv[1], sys.argv[2], sys.argv[3]
    size = '1536x1024' if mode == 'bg' else '1024x1024'
    raw, usage = gen(prompt, size=size)
    tmp = out + '.raw.png'
    io.open(tmp, 'wb').write(raw)
    if mode == 'bg':
        Image.open(io.BytesIO(raw)).save(out)
    else:
        chroma_key(raw, out)
        print('QA:', json.dumps(qa(out), ensure_ascii=False))
    if usage:
        print('usage:', json.dumps(usage))
    print('saved:', out, '| raw kept:', tmp)
