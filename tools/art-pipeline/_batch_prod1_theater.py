# -*- coding: utf-8 -*-
"""量产批1:剧场 3 板(1536x1024 四带合板)+分隔条像素扫描切片。"""
import io, sys, json, base64, time, urllib.request, os
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')
from PIL import Image
import numpy as np

KEYFILE = r'F:/godot fair duet/create/Life Rewind Spin to Win/key/灵耀codexAPI.txt'
API = 'https://api.lingyaoai.com/v1/images/generations'
ROOT = r'F:/deer-flow/Life Rewind Spin to Win/plaice'
PROD = os.path.join(ROOT, 'art-prod', 'theater')

STYLE = ("Same warm hand-painted anime style with soft pixel-grain texture, muted warm color palette, thick dark-brown outlines on characters, "
         "cozy nostalgic campus atmosphere, HD hand-drawn game scene quality, same scale and same color grading in all four bands, "
         "identical camera angle in all bands unless a band describes its own place. No text, labels, watermarks or UI anywhere.")
HEADER = ("A WIDE LANDSCAPE image (width much greater than height, 3:2 landscape orientation): FOUR stacked horizontal banner bands of equal height, "
          "separated by thin 8-pixel solid cream divider strips, for a campus card game theater. IMPORTANT: landscape orientation, the image is wider than it is tall. "
          "Each band is a COMPLETE, SELF-CONTAINED ultra-wide 6:1 scene with its own horizon, background depth and characters filling the band from left edge to right edge — "
          "each band reads as a finished wide cinema banner, cute chibi schoolchildren in white shirts with red neckerchiefs fully inside their band, "
          "nothing cut by band edges, no content crossing dividers.\n\n")

BOARDS = [
    ("board1_four_seasons",
     "Band 1 (top): spring classroom lesson — cherry blossom petals drifting past the windows, fresh green trees outside, chibi schoolchildren writing at wooden desks seen from behind, teacher at the green chalkboard, round clock, warm sunlight.\n"
     "Band 2: the SAME classroom, SAME camera angle and composition, in summer — lush deep-green trees outside, bright cicada-summer light, ceiling lamps on, students fanning themselves while writing.\n"
     "Band 3: the SAME classroom, SAME angle, in autumn — orange and red maple leaves outside the windows, golden afternoon light, students in the same uniform writing.\n"
     "Band 4: the SAME classroom, SAME angle, in winter — snow covering the view outside, cool pale daylight with a warm heater glow in the corner, students writing with scarves over their chairs."),
    ("board2_subjects",
     "Band 1 (top): math lesson — the green chalkboard covered with drawn geometric shapes, triangles and circles diagrams, students holding rulers and drafting compasses at their desks, teacher pointing at a diagram.\n"
     "Band 2: English lesson — colorful alphabet picture posters on the wall, teacher holding up a picture card, students raising hands eagerly.\n"
     "Band 3: physics and chemistry laboratory — students wearing safety goggles at lab benches with flasks, test tubes and a microscope, careful warm light.\n"
     "Band 4: library self-study — students reading quietly among tall wooden bookshelves, small green reading lamps on the tables, dust motes in soft light."),
    ("board3_moments",
     "Band 1 (top): evening self-study classroom — students studying quietly under warm desk-lamp and ceiling-lamp light, dark blue night with moonlight outside the windows.\n"
     "Band 2: school gate at dusk after class — students with backpacks walking out through the school gate, warm orange sunset sky, street lamps just lit.\n"
     "Band 3: award ceremony — a student standing on a podium stage receiving a golden trophy, red ribbon and confetti, classmates clapping below the stage.\n"
     "Band 4: sports day — a running track finish line, one student dashing forward with classmates cheering and waving small flags, the school building behind."),
]

def read_key():
    return [l.strip() for l in io.open(KEYFILE, encoding='utf-8').read().splitlines() if l.strip().startswith('sk-')][2]

def gen(prompt, out):
    payload = {'model':'gpt-image-2.6-sunburst','prompt':prompt,'n':1,'size':'1536x1024','quality':'standard'}
    req = urllib.request.Request(API, data=json.dumps(payload).encode(),
        headers={'Authorization':'Bearer '+read_key(), 'Content-Type':'application/json'})
    with urllib.request.urlopen(req, timeout=300) as r:
        body = json.loads(r.read().decode())
    raw = base64.b64decode(body['data'][0]['b64_json'])
    io.open(out,'wb').write(raw)
    return body.get('usage',{}).get('total_tokens')

def slice_bands(path, out_prefix):
    im = Image.open(path).convert('RGB')
    a = np.asarray(im).astype(int)
    h, w, _ = a.shape
    if h > w:
        return None, 'portrait'
    row_mean = a.mean(axis=(1,2)); row_std = a.std(axis=(1,2))
    div = [y for y in range(h) if row_mean[y] > 215 and row_std[y] < 28]
    groups = []
    for y in div:
        if groups and y - groups[-1][-1] <= 2: groups[-1].append(y)
        else: groups.append([y])
    centers = [int(np.mean(g)) for g in groups if len(g) >= 3]
    if len(centers) != 3:
        return None, f'dividers={len(centers)}'
    bands = []
    prev = 0
    for c in centers + [h]:
        bands.append((prev, c)); prev = c
    bands = [(t, b) for t, b in bands if b - t > 60]
    if len(bands) != 4:
        return None, f'bands={len(bands)}'
    names = ['b1','b2','b3','b4']
    ratios = []
    for i, (t, b) in enumerate(bands):
        band = im.crop((0, t, w, b))
        band.save(f'{out_prefix}_{names[i]}.png')
        ratios.append(round(w/(b-t), 2))
    return ratios, 'ok'

def main():
    os.makedirs(PROD, exist_ok=True)
    log = []
    for board_name, body in BOARDS:
        prompt = HEADER + body + '\n\n' + STYLE
        tries = 0
        while True:
            tries += 1
            sheet = os.path.join(PROD, f'{board_name}.png')
            try:
                tokens = gen(prompt, sheet)
            except Exception as e:
                print(f'[{board_name}] try{tries} GEN FAIL: {e}', flush=True); time.sleep(10); continue
            from PIL import Image as I2
            sz = I2.open(sheet).size
            ratios, status = slice_bands(sheet, os.path.join(PROD, f'{board_name}'))
            print(f'[{board_name}] try{tries} gen {sz} tokens={tokens} slice={status} ratios={ratios}', flush=True)
            if status == 'ok' or tries >= 3:
                log.append({'board': board_name, 'tries': tries, 'status': status, 'ratios': ratios, 'tokens': tokens})
                break
            time.sleep(5)
    json.dump(log, open(os.path.join(PROD, '_batch_log.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print('THEATER DONE', json.dumps(log, ensure_ascii=False), flush=True)

if __name__ == '__main__':
    main()
