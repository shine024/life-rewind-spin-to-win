# -*- coding: utf-8 -*-
"""量产批1:图标 5 板(3x3 sheet 品红底)生成+切片+改名 <id>.png。"""
import io, sys, json, base64, time, urllib.request, os, shutil, subprocess
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')
from PIL import Image

KEYFILE = r'F:/godot fair duet/create/Life Rewind Spin to Win/key/灵耀codexAPI.txt'
API = 'https://api.lingyaoai.com/v1/images/generations'
ROOT = r'F:/deer-flow/Life Rewind Spin to Win/plaice'
PROD = os.path.join(ROOT, 'art-prod')
EXTRACT = os.path.join(ROOT, 'tools/agent-sprite-forge/skills/generate2dmap/scripts/extract_prop_pack.py')

def read_key():
    return [l.strip() for l in io.open(KEYFILE, encoding='utf-8').read().splitlines() if l.strip().startswith('sk-')][2]

def gen(prompt, size, quality, out):
    payload = {'model':'gpt-image-2.6-sunburst','prompt':prompt,'n':1,'size':size,'quality':quality}
    req = urllib.request.Request(API, data=json.dumps(payload).encode(),
        headers={'Authorization':'Bearer '+read_key(), 'Content-Type':'application/json'})
    with urllib.request.urlopen(req, timeout=300) as r:
        body = json.loads(r.read().decode())
    raw = base64.b64decode(body['data'][0]['b64_json'])
    io.open(out,'wb').write(raw)
    return body.get('usage',{}).get('total_tokens')

STYLE = ("Same warm hand-painted campus card-game item style, soft pixel-grain texture, muted warm color palette, "
         "thick dark-brown outlines, flat soft cel shading, side view, same scale for every prop, complete silhouettes. "
         "Each prop sits fully inside the central 50-60% of its own cell, with empty background on all four sides. "
         "No branch, roof, glow, smoke, shadow or fragment touches or crosses a cell edge. "
         "Background: 100% flat #FF00FF magenta, no gradient, texture, shadow or floor. "
         "No text, labels, UI, watermark, grid lines, borders or guide marks.")

BOARDS = [
    ("board1_equipment", [
        ("bookset", "a wooden study-room furniture set with a bookshelf, a desk lamp and a small globe"),
        ("gym", "a small home gym corner set with dumbbells and a jump rope on a rack"),
        ("hobbyact", "an artist palette with paint brushes and a folded art smock"),
        ("artset", "a small piano keyboard with a violin and crossed paint brushes"),
        ("labkit", "a chemistry lab kit with flasks, test tubes and safety goggles"),
        ("house", "a cute two-story model house with a tiny school badge over its gate"),
        ("cram", "a small schoolhouse building with a glowing entrance sign board"),
        ("tutor", "a teacher pointer stick resting on an open lesson notebook with glasses"),
        ("spring", "a cheerful yellow school bus with cherry blossom petals drifting"),
    ]),
    ("board2_books_tools", [
        ("bagpack", "a sturdy blue school backpack with a front pocket and keychain"),
        ("printer", "a binder full of loose-leaf exercise pages with red correction marks"),
        ("polyaBook", "a thick hardcover problem-solving book with a compass emblem on the cover"),
        ("nce", "a red-covered English textbook with a small globe emblem"),
        ("xueba", "a neat stack of study notes tied with a ribbon and a gold star on top"),
        ("aiTablet", "a slim tablet device with a glowing brain-circuit emblem on its screen"),
        ("lockclip", "a metal binder clip shaped like a padlock"),
        ("intel", "an envelope of school dossiers with a magnifying glass on top"),
        ("cornell", "an open notebook with two neat ruled columns of handwriting-like line strokes"),
    ]),
    ("board3_methods", [
        ("cuotiben", "a notebook with a bold red cross stamp on its cover"),
        ("kewai", "a flashcard deck arranged in a circular cycle with curved arrows"),
        ("mindmap", "a hand-drawn mind map with colorful branches radiating from one center node"),
        ("pomodoro", "a tomato-shaped kitchen timer with a winding key"),
        ("contest", "a golden trophy cup with a small laurel wreath"),
        ("morning", "a rising sun emblem over an open book with three colorful bookmark tabs"),
        ("feynman", "a small chalkboard easel with a stick-figure diagram and a pointer"),
        ("ebbinghaus", "a calendar page with a curved forgetting-curve line chart drawn on it"),
        ("polya", "a folding ruler and a drafting compass crossed over four small step blocks stacked like stairs"),
    ]),
    ("board4_tickets_consumables", [
        ("sticker", "a sheet of band-aid shaped stickers with tiny red cross prints"),
        ("rerollcore", "a glowing six-sided dice core surrounded by sparkles"),
        ("reroll", "a raffle ticket stub with a dice emblem and perforated edge"),
        ("energy", "a soda can with a lightning bolt printed on the label"),
        ("lockticket", "a ticket stub with a padlock emblem"),
        ("sprint", "a card with a dartboard target and a flying arrow"),
        ("questRefresh", "a card with two circular refresh arrows"),
        ("mindcard", "a dark purple card with a cute little devil face emblem"),
        ("checkup", "a medical checkup card with a stethoscope emblem"),
    ]),
    ("board5_family_social", [
        ("talk", "a warm round speech bubble with a small heart inside"),
        ("money", "a red envelope with a gold coin peeking out"),
        ("expect", "a clipboard with a checklist and small stars"),
        ("friends", "two linked friendship bracelet charms with tiny stars"),
        ("love", "a love letter envelope sealed with a small heart sticker"),
        ("phone", "a smartphone with colorful rounded app tiles on screen"),
        ("console", "a retro handheld game console with buttons and a small screen"),
        ("metacog", "a small hand mirror with a thoughtful star above it"),
    ]),
]

def main():
    os.makedirs(os.path.join(PROD, 'icons'), exist_ok=True)
    os.makedirs(os.path.join(PROD, 'icons', '_sheets'), exist_ok=True)
    log = []
    for board_name, props in BOARDS:
        labels = ','.join(p[0] for p in props)
        listing = '\n'.join(f'{i+1}. {p[1]}' for i, p in enumerate(props))
        prompt = f"Create one 3x3 prop sheet for a warm campus card game, row-major:\n{listing}\n{STYLE}"
        tries = 0
        while True:
            tries += 1
            sheet_path = os.path.join(PROD, 'icons', '_sheets', f'{board_name}.png')
            try:
                tokens = gen(prompt, '1536x1024', 'low', sheet_path)
                print(f'[{board_name}] try{tries} generated ({tokens} tokens)', flush=True)
            except Exception as e:
                print(f'[{board_name}] try{tries} GEN FAIL: {e}', flush=True)
                time.sleep(10)
                continue
            out_dir = os.path.join(PROD, 'icons', '_extracted', board_name)
            if os.path.exists(out_dir):
                shutil.rmtree(out_dir, ignore_errors=True)
            r = subprocess.run([sys.executable, EXTRACT, '--input', sheet_path, '--rows', '3', '--cols', '3',
                '--grid-rounding', 'nearest', '--labels', labels, '--output-dir', out_dir,
                '--reject-edge-touch', '--despill-radius', '3', '--alpha-hygiene', 'both'],
                capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=300)
            line = (r.stdout.strip().splitlines() or [''])[-1]
            try:
                manifest = json.loads(line)
            except Exception:
                print(f'[{board_name}] try{tries} EXTRACT FAIL: {line[:200]} {r.stderr[-200:]}', flush=True)
                time.sleep(5)
                continue
            qa_ok = manifest.get('qa') == 'pass' and manifest.get('rejected', 1) == 0
            print(f'[{board_name}] try{tries} extract qa={manifest.get("qa")} accepted={manifest.get("accepted")} rejected={manifest.get("rejected")} warn={manifest.get("warnings")}', flush=True)
            if qa_ok or tries >= 3:
                log.append({'board': board_name, 'tries': tries, 'qa': manifest.get('qa'), 'accepted': manifest.get('accepted'), 'tokens': tokens})
                # 拷到 icons/<id>.png(用 manifest display_name 映射)
                entries = manifest.get('props') or manifest.get('items') or []
                for e in entries:
                    disp = e.get('display_name') or e.get('label')
                    folder = e.get('folder') or disp
                    src = os.path.join(out_dir, str(folder), 'prop.png')
                    dst = os.path.join(PROD, 'icons', f'{disp}.png')
                    shutil.copyfile(src, dst)
                break
            time.sleep(5)
    json.dump(log, open(os.path.join(PROD, 'icons', '_batch_log.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print('ALL BOARDS DONE', json.dumps(log, ensure_ascii=False), flush=True)

if __name__ == '__main__':
    main()
