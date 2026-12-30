# -*- coding: utf-8 -*-
"""批 3:结局图主角统一男主——i2i reference-guided 重掷 6 张女主版。"""
import io, sys, json, base64, time, urllib.request, os
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')
from PIL import Image

ENDINGS = [
    ('perfect', 'a proud student holding an acceptance letter at a sunlit old wooden desk, golden morning light flooding the room, floating dust motes glowing, warm golden triumphant tender palette'),
    ('comeback', 'a determined student silhouetted against a blazing sunrise classroom window, an upward trending line drawn in light across the blackboard, backlit warm orange defiant hopeful palette'),
    ('balanced', 'a calm student closing a book as gentle sunset light fills an ordinary classroom, soft orange-amber palette, serene quiet contentment'),
    ('specialty', 'a young artist holding paint brushes on a small stage under a warm spotlight, colorful paint splashes in the air, an easel with a finished painting beside, confident vibrant warm stage palette'),
    ('intl', 'a student with a suitcase and boarding pass at a huge airport window, blue sky with clouds and an aircraft taking off outside, open cool-blue palette with warm sunlight accents'),
    ('ordinary', 'an ordinary university gate in soft afternoon light, a student with a diploma tube walking calmly toward the viewer, muted warm-neutral palette, peaceful unremarkable happiness'),
    ('zhuanke', 'a student standing before a modest college gate on an overcast day, backpack on shoulder, cool grey-blue palette with one small warm lamp glowing beside the gate, humble quiet resolve'),
    ('relapse', 'an empty dim classroom with scattered textbooks on the floor and one abandoned chair, cold desaturated grey-blue palette, heavy silent stillness, a single window with pale light'),
    ('judge', 'a mysterious grand hall with a giant unfurled scroll and a glowing golden seal stamp, deep purple and gold palette, solemn majestic atmosphere, faint lantern light'),
    ('burnoutTop', 'a golden trophy on a hospital bedside table beside a softly burning candle, a tired young professional resting in bed with a faint smile, contrasting warm gold and pale blue palette, bittersweet glory'),
    ('layoff', 'a young professional in office wear standing by a rainy office window holding a letter envelope, cold grey corporate palette, city towers outside, quiet disappointment'),
    ('smallJoy', 'a student on a cozy balcony with sunflowers in pots and a cat napping nearby, warm yellow afternoon palette, simple everyday happiness'),
    ('burnoutDead', 'a dark office desk late at night with a cold glowing screen, an exhausted young professional slumped over the desk, a single small candle flame beside, cold grey-blue palette with one warm flame point, tragic stillness'),
]

KEYFILE = r'F:/godot fair duet/create/Life Rewind Spin to Win/key/灵耀codexAPI.txt'
API = 'https://api.lingyaoai.com/v1/images/edits'
REF = r'F:/deer-flow/Life Rewind Spin to Win/plaice/art-prod/endings/zhuanke.png'
PROD = r'F:/deer-flow/Life Rewind Spin to Win/plaice/art-prod/endings'
FEMALE = ['balanced', 'comeback', 'layoff', 'perfect', 'smallJoy', 'specialty']

def read_key():
    return [l.strip() for l in io.open(KEYFILE, encoding='utf-8').read().splitlines() if l.strip().startswith('sk-')][2]

def ref_b64():
    im = Image.open(REF).convert('RGB')
    im.thumbnail((1024, 1024))
    buf = io.BytesIO()
    im.save(buf, 'JPEG', quality=88)
    b64 = base64.b64encode(buf.getvalue()).decode()
    print('ref b64 size:', len(b64), 'bytes')
    return b64

def gen_edit(prompt, img_b64, model, out):
    payload = {'model': model, 'prompt': prompt, 'image': img_b64, 'mode': 'RGB',
               'size': '1536x864', 'n': 1}
    req = urllib.request.Request(API, data=json.dumps(payload).encode(),
        headers={'Authorization': 'Bearer ' + read_key(), 'Content-Type': 'application/json'})
    with urllib.request.urlopen(req, timeout=300) as r:
        body = json.loads(r.read().decode())
    item = body['data'][0]
    if item.get('b64_json'):
        raw = base64.b64decode(item['b64_json'])
    else:
        with urllib.request.urlopen(item['url'], timeout=120) as r:
            raw = r.read()
    io.open(out, 'wb').write(raw)
    return body.get('usage')

SCENE = {eid: sc for eid, sc in ENDINGS}
KEEP = ("Keep the exact same scene, composition, camera, lighting and emotional color palette as described. "
        "Hand-painted anime art style with soft pixel-grain texture, muted palette, thick dark-brown outlines, "
        "cozy nostalgic campus atmosphere, HD illustration, 16:9 card framing. No text, no UI, no watermark.")

def main():
    img_b64 = ref_b64()
    log = []
    for eid in FEMALE:
        scene = SCENE[eid]
        prompt = (f"Replace the main character with THE SAME BOY as in the reference image: identical face, identical short dark hair, "
                  f"identical white shirt with dark blue jacket uniform, identical build. "
                  f"Scene: {scene}. {KEEP}")
        tries = 0
        while True:
            tries += 1
            model = 'gpt-image-2.6-sunburst' if tries == 1 else 'gpt-image-2'
            raw_path = os.path.join(PROD, f'_{eid}_i2i_raw.png')
            try:
                usage = gen_edit(prompt, img_b64, model, raw_path)
                print(f'[{eid}] try{tries} model={model} generated usage={usage}', flush=True)
            except urllib.error.HTTPError as e:
                print(f'[{eid}] try{tries} model={model} FAIL {e.code}: {e.read().decode()[:150]}', flush=True)
                if tries >= 4:
                    log.append({'id': eid, 'status': 'FAILED'}); break
                time.sleep(8); continue
            except Exception as e:
                print(f'[{eid}] try{tries} model={model} FAIL: {type(e).__name__} {str(e)[:120]}', flush=True)
                if tries >= 4:
                    log.append({'id': eid, 'status': 'FAILED'}); break
                time.sleep(8); continue
            im = Image.open(raw_path)
            w, h = im.size
            im = im.convert('RGB')
            target = 1028 / 578
            if abs(w / h - target) > 0.01:
                if w / h > target:
                    nw = round(h * target); x0 = (w - nw) // 2; im = im.crop((x0, 0, x0 + nw, h))
                else:
                    nh = round(w / target); y0 = (h - nh) // 2; im = im.crop((0, y0, w, y0 + nh))
            im = im.resize((1028, 578), Image.LANCZOS)
            im.save(os.path.join(PROD, f'{eid}.png'))
            os.remove(raw_path)
            print(f'[{eid}] try{tries} saved 1028x578 (src {w}x{h})', flush=True)
            log.append({'id': eid, 'tries': tries, 'model': model, 'src': f'{w}x{h}'}); break
    json.dump(log, open(os.path.join(PROD, '_batch3_log.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print('BATCH3 DONE', json.dumps(log, ensure_ascii=False), flush=True)

if __name__ == '__main__':
    main()
