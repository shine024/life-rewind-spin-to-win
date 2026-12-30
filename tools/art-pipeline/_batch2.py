# -*- coding: utf-8 -*-
"""量产批 2:结局 13 张(16:9 standard)+ 徽章/方法/瑕疵/能力 8 板(low)。argv 选路:endings | boards"""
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

STYLE_ICON = ("Same warm hand-painted campus card-game item style, soft pixel-grain texture, muted warm color palette, "
              "thick dark-brown outlines, flat soft cel shading, side view, same scale for every prop, complete silhouettes. "
              "Each prop sits centered inside the central 50% of its own cell with WIDE empty margins on all four sides, nothing near the cell edges. "
              "No branch, roof, glow, smoke, shadow or fragment touches or crosses a cell edge. "
              "Background: 100% flat #FF00FF magenta, no gradient, texture, shadow or floor. "
              "No text, labels, UI, watermark, grid lines, borders or guide marks.")

# ---------------- endings ----------------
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

def run_endings():
    out_dir = os.path.join(PROD, 'endings')
    os.makedirs(out_dir, exist_ok=True)
    log = []
    for eid, scene in ENDINGS:
        prompt = (f"16:9 storybook illustration card for a campus life game ending scene: {scene}. "
                  "Hand-painted anime art style with soft pixel-grain texture, muted color palette, thick dark-brown outlines on figures, "
                  "cozy nostalgic campus atmosphere, HD illustration, single self-contained card composition, cinematic 16:9 framing, "
                  "the main character present and fully visible in frame. No text, no letters, no UI, no watermark, no border frame.")
        tries = 0
        while True:
            tries += 1
            raw_path = os.path.join(out_dir, f'_{eid}_raw.png')
            try:
                tokens = gen(prompt, '1536x864', 'standard', raw_path)
            except Exception as e:
                print(f'[endings:{eid}] try{tries} GEN FAIL: {e}', flush=True); time.sleep(10); continue
            im = Image.open(raw_path)
            w, h = im.size
            # 中心裁到精确 16:9 再缩 1028x578
            target = 1028 / 578
            if abs(w / h - target) > 0.01:
                if w / h > target:
                    nw = round(h * target); x0 = (w - nw) // 2; im = im.crop((x0, 0, x0 + nw, h))
                else:
                    nh = round(w / target); y0 = (h - nh) // 2; im = im.crop((0, y0, w, y0 + nh))
            im = im.resize((1028, 578), Image.LANCZOS)
            final = os.path.join(out_dir, f'{eid}.png')
            im.save(final)
            os.remove(raw_path)
            ok = im.size == (1028, 578)
            print(f'[endings:{eid}] try{tries} {w}x{h} -> 1028x578 ok={ok} tokens={tokens}', flush=True)
            if ok or tries >= 3:
                log.append({'id': eid, 'tries': tries, 'tokens': tokens}); break
            time.sleep(5)
    json.dump(log, open(os.path.join(out_dir, '_batch_log.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print('ENDINGS DONE', len(log), flush=True)

# ---------------- boards ----------------
def sheet_board(name, rows, out_subdir='icons', quality='low'):
    """rows: list[(label, desc)]"""
    board_dir = os.path.join(PROD, out_subdir)
    os.makedirs(os.path.join(board_dir, '_sheets'), exist_ok=True)
    labels = ','.join(r[0] for r in rows)
    listing = '\n'.join(f'{i+1}. {d}' for i, (_, d) in enumerate(rows))
    prompt = f"Create one 3x3 prop sheet for a warm campus card game, row-major:\n{listing}\n{STYLE_ICON}"
    empty_cells = 9 - len(rows)
    tries = 0
    while True:
        tries += 1
        sheet_path = os.path.join(board_dir, '_sheets', f'{name}.png')
        try:
            tokens = gen(prompt, '1536x1024', quality, sheet_path)
            print(f'[{name}] try{tries} generated ({tokens} tokens)', flush=True)
        except Exception as e:
            print(f'[{name}] try{tries} GEN FAIL: {e}', flush=True); time.sleep(10); continue
        out_dir = os.path.join(board_dir, '_extracted', name)
        if os.path.exists(out_dir):
            shutil.rmtree(out_dir, ignore_errors=True)
        cmd = [sys.executable, EXTRACT, '--input', sheet_path, '--rows', '3', '--cols', '3',
               '--grid-rounding', 'nearest', '--labels', labels, '--output-dir', out_dir,
               '--reject-edge-touch', '--despill-radius', '3', '--alpha-hygiene', 'floor']
        if empty_cells:
            cmd[cmd.index('--labels') + 1] = labels + ',' + ','.join(['empty'] * empty_cells)
        r = subprocess.run(cmd, capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=300)
        try:
            m = json.loads(r.stdout.strip().splitlines()[-1])
        except Exception:
            print(f'[{name}] try{tries} EXTRACT FAIL: {r.stdout[-150:]} {r.stderr[-150:]}', flush=True); time.sleep(5); continue
        print(f'[{name}] try{tries} qa={m.get("qa")} accepted={m.get("accepted")} rejected={m.get("rejected")} warn={m.get("warnings")}', flush=True)
        qa_ok = m.get('qa') == 'pass' and m.get('rejected', 1) == empty_cells
        if qa_ok or tries >= 3:
            return {'board': name, 'tries': tries, 'qa': m.get('qa'), 'accepted': m.get('accepted'),
                    'rejected': m.get('rejected'), 'tokens': tokens, 'manifest': m, 'out_dir': out_dir}
        time.sleep(5)

BADGE_STYLE = ("warm hand-painted campus card-game badge style, soft pixel-grain texture, muted warm color palette, "
               "thick dark-brown outlines, round badge composition")

BADGE_BOARDS = [
    ('badges_board1', [
        ('listen_lv1', f'sprout tier: a small simple ear with one tiny sound wave, pale colors, minimal detail, {BADGE_STYLE}'),
        ('listen_lv2', f'formed tier: an ear with flowing musical sound waves, fuller detail and richer colors, {BADGE_STYLE}'),
        ('listen_lv3', f'instinct tier: a golden-rimmed ear with a radiating sound wave halo, ornate and glorious, {BADGE_STYLE}'),
        ('homework_lv1', f'sprout tier: a single pencil on a small checklist card, pale and simple, {BADGE_STYLE}'),
        ('homework_lv2', f'formed tier: a pencil writing on a checklist with checkmarks, fuller detail, {BADGE_STYLE}'),
        ('homework_lv3', f'instinct tier: a golden checklist with a fancy fountain pen and a radiant finish flag, ornate, {BADGE_STYLE}'),
        ('handup_lv1', f'sprout tier: a single small raised hand, pale and simple, {BADGE_STYLE}'),
        ('handup_lv2', f'formed tier: a raised hand with eager sparkles and a speech bubble, fuller detail, {BADGE_STYLE}'),
        ('handup_lv3', f'instinct tier: a golden raised hand with a radiant speech burst halo, ornate and glorious, {BADGE_STYLE}'),
    ]),
    ('badges_board2', [
        ('sleep_lv1', f'sprout tier: a small crescent moon with one tiny star, pale and simple, {BADGE_STYLE}'),
        ('sleep_lv2', f'formed tier: a crescent moon over a soft pillow with z-shaped night wisps, fuller detail, {BADGE_STYLE}'),
        ('sleep_lv3', f'instinct tier: a golden crescent moon with a radiant night-sky halo and drifting stars, ornate, {BADGE_STYLE}'),
        ('notes_lv1', f'sprout tier: a small closed notebook with one pen line, pale and simple, {BADGE_STYLE}'),
        ('notes_lv2', f'formed tier: an open notebook with neat ruled lines and a pen, fuller detail, {BADGE_STYLE}'),
        ('notes_lv3', f'instinct tier: a golden open notebook with glowing page edges and a quill, ornate, {BADGE_STYLE}'),
        ('morning_lv1', f'sprout tier: a tiny rising sun over a book edge, pale and simple, {BADGE_STYLE}'),
        ('morning_lv2', f'formed tier: a warm rising sun over an open book with reading light rays, fuller detail, {BADGE_STYLE}'),
        ('morning_lv3', f'instinct tier: a glorious golden sunrise over an open book with a radiant dawn halo, ornate, {BADGE_STYLE}'),
    ]),
    ('badges_board3', [
        ('timemanage_lv1', f'sprout tier: a small simple alarm clock, pale colors, minimal detail, {BADGE_STYLE}'),
        ('timemanage_lv2', f'formed tier: an alarm clock with a tidy schedule card beside it, fuller detail, {BADGE_STYLE}'),
        ('timemanage_lv3', f'instinct tier: a golden alarm clock commanding a ring of orbiting schedule cards, ornate, {BADGE_STYLE}'),
        ('review_lv1', f'sprout tier: a small notebook page with one red cross mark, pale and simple, {BADGE_STYLE}'),
        ('review_lv2', f'formed tier: a notebook with red cross marks and a curved revisit arrow, fuller detail, {BADGE_STYLE}'),
        ('review_lv3', f'instinct tier: a golden notebook encircled by a complete cycle of glowing arrows, ornate, {BADGE_STYLE}'),
        ('exercise_lv1', f'sprout tier: a small single running shoe, pale and simple, {BADGE_STYLE}'),
        ('exercise_lv2', f'formed tier: a running shoe with motion speed lines and a small medal, fuller detail, {BADGE_STYLE}'),
        ('exercise_lv3', f'instinct tier: a golden running shoe with a radiant finish-line ribbon halo, ornate, {BADGE_STYLE}'),
    ]),
    ('badges_board4', [
        ('eveningReview_lv1', f'sprout tier: a small moon above a closed notebook, pale and simple, {BADGE_STYLE}'),
        ('eveningReview_lv2', f'formed tier: a crescent moon watching over an open notebook with review marks, fuller detail, {BADGE_STYLE}'),
        ('eveningReview_lv3', f'instinct tier: a golden moon and open notebook wrapped in a radiant night-glow halo, ornate, {BADGE_STYLE}'),
        ('preview_lv1', f'sprout tier: a single small eye over a book corner, pale and simple, {BADGE_STYLE}'),
        ('preview_lv2', f'formed tier: a bright eye reading ahead over open book pages with a forward arrow, fuller detail, {BADGE_STYLE}'),
        ('preview_lv3', f'instinct tier: a golden eye with a far-sighted radiant gaze sweeping across glowing pages, ornate, {BADGE_STYLE}'),
        ('nap_lv1', f'sprout tier: a small bed with one tiny Z wisp, pale and simple, {BADGE_STYLE}'),
        ('nap_lv2', f'formed tier: a cozy little bed with a pillow and floating Z wisps, fuller detail, {BADGE_STYLE}'),
        ('nap_lv3', f'instinct tier: a golden cozy bed with a radiant dream-cloud halo and drifting Z stars, ornate, {BADGE_STYLE}'),
    ]),
    ('badges_board5', [
        ('digitalDetox_lv1', f'sprout tier: a small phone with one thin restraint band, pale and simple, {BADGE_STYLE}'),
        ('digitalDetox_lv2', f'formed tier: a phone resting face-down with a peaceful leaf beside it, fuller detail, {BADGE_STYLE}'),
        ('digitalDetox_lv3', f'instinct tier: a golden phone asleep under a radiant lotus of calm light, ornate, {BADGE_STYLE}'),
    ]),
]

METHODS_NEW_BOARD = ('methods_new_board', [
    ('jiaocha', 'flashcards from different subjects shuffled and interleaved with mixing arrows crossing between them'),
    ('ziceshi', 'a closed book with a self-quiz card beside it and a target with a hit checkmark'),
    ('shuangchong', 'a picture card and a word card merging together into one bright joined image'),
    ('gongdian', 'a small palace facade with tiny memory items floating at its doorways'),
    ('zhuiwen', 'a lightbulb with branching speech bubbles of question marks reaching deeper'),
    ('zijiejeshi', 'an open book with small speech bubbles explaining its content outward'),
    ('mubiao', 'a ladder of small goal steps rising to a flag at the top'),
])

FIX_BOARD = ('fix_board', [
    ('kewai', 'a flashcard in the center with a complete unbroken circular cycle of four arrows ringing around it, entire circle well inside the cell'),
    ('rerollcore', 'a glowing six-sided dice in the center with a full ring of sparkles evenly around it, entire ring well inside the cell'),
    ('metacog', 'a small hand mirror in the center with a thoughtful star floating directly above it, all well inside the cell'),
    ('morning', 'a rising sun over an open book with three bookmark tabs, centered with generous margins'),
])

ABILITY_BOARD = ('ability_board', [
    ('thinking', 'a glowing brain with a small gear and a lightbulb emblem, thoughtful spark'),
    ('memory', 'a golden small elephant figurine holding a tiny book with its trunk'),
    ('learning', 'an open book with a small green sprout growing from its pages and a rising arrow'),
])

def run_boards():
    log = []
    # 徽章 5 板 -> badges/
    for name, rows in BADGE_BOARDS:
        res = sheet_board(name, rows, out_subdir='badges')
        m = res['manifest']
        for e in (m.get('geometry') or []):
            disp = e.get('display_name')
            if e.get('status') != 'ok' or not disp or disp.startswith('prop-'):
                continue
            src = os.path.join(res['out_dir'], str(disp).lower().replace('_', '-'), 'prop.png')
            if os.path.exists(src):
                shutil.copyfile(src, os.path.join(PROD, 'badges', f'{disp}.png'))
        log.append({k: res[k] for k in ('board','tries','qa','accepted','rejected','tokens')})
        time.sleep(3)
    # 方法新 7 + 能力 3 -> icons/
    for name, rows in [METHODS_NEW_BOARD, ABILITY_BOARD]:
        res = sheet_board(name, rows, out_subdir='icons')
        m = res['manifest']
        for e in (m.get('geometry') or []):
            disp = e.get('display_name')
            if e.get('status') != 'ok' or not disp or disp.startswith('prop-'):
                continue
            src = os.path.join(res['out_dir'], str(disp).lower().replace('_', '-'), 'prop.png')
            if os.path.exists(src):
                shutil.copyfile(src, os.path.join(PROD, 'icons', f'{disp}.png'))
        log.append({k: res[k] for k in ('board','tries','qa','accepted','rejected','tokens')})
        time.sleep(3)
    # 瑕疵重修 4 -> icons/ 覆盖
    res = sheet_board(FIX_BOARD[0], FIX_BOARD[1], out_subdir='icons')
    m = res['manifest']
    for e in (m.get('geometry') or []):
        disp = e.get('display_name')
        if e.get('status') != 'ok' or not disp or disp.startswith('prop-'):
            continue
        src = os.path.join(res['out_dir'], str(disp).lower().replace('_', '-'), 'prop.png')
        if os.path.exists(src):
            shutil.copyfile(src, os.path.join(PROD, 'icons', f'{disp}.png'))
    log.append({k: res[k] for k in ('board','tries','qa','accepted','rejected','tokens')})
    json.dump(log, open(os.path.join(PROD, '_batch2_boards_log.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print('BOARDS DONE', json.dumps(log, ensure_ascii=False), flush=True)

if __name__ == '__main__':
    if sys.argv[1] == 'endings':
        run_endings()
    else:
        run_boards()
