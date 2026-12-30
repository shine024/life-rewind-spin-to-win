# -*- coding: utf-8 -*-
"""sprite sheet 切片 + 静态场景入库(小剧场批 2026-12-30)。

用法:
  切帧:  python -I tools/_sheet_slice.py --sheet <png> --rows N --out godot/assets/theater/<id>
          竖排 N 行=动画帧,按行等分切片;帧高 round 取整后统一 resize,
          输出 frame_00.png .. frame_<N-1>.png(1024×204)
  静态:  python -I tools/_sheet_slice.py --static <png> --out godot/assets/theater/<id>.png
          方图原样入库(组件 STRETCH_KEEP_ASPECT_COVERED 自动中带裁切)
  批量:  python -I tools/_sheet_slice.py --batch 原型/生图/theater_20261230 --map <id>=<rows|static>,...
"""
import argparse
from pathlib import Path

from PIL import Image


def slice_sheet(png: Path, rows: int, out_dir: Path, frame_w: int = 1024, frame_h: int = 204) -> list:
    im = Image.open(png).convert("RGBA")
    W, H = im.size
    if H % rows != 0 and abs(H / rows - round(H / rows)) > 1.0:
        raise SystemExit(f"FAIL 行高非整数且偏差过大: {W}x{H} / {rows} 行")
    out_dir.mkdir(parents=True, exist_ok=True)
    outs = []
    for i in range(rows):
        y0 = round(i * H / rows)
        y1 = round((i + 1) * H / rows)
        frame = im.crop((0, y0, W, y1))
        if frame.size != (frame_w, frame_h):
            frame = frame.resize((frame_w, frame_h), Image.LANCZOS)
        f = out_dir / f"frame_{i:02d}.png"
        frame.save(f)
        outs.append(f)
    return outs


def copy_static(png: Path, out: Path) -> Path:
    im = Image.open(png).convert("RGBA")
    out.parent.mkdir(parents=True, exist_ok=True)
    im.save(out)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sheet", help="sprite sheet png(竖排 N 行)")
    ap.add_argument("--static", help="静态场景 png")
    ap.add_argument("--rows", type=int, default=5)
    ap.add_argument("--frame-h", type=int, default=204)
    ap.add_argument("--out", required=True)
    ap.add_argument("--batch", help="产物目录(与 --map 配合批量)")
    ap.add_argument("--map", help="id=rows|static[|src_file],逗号分隔")
    args = ap.parse_args()

    if args.batch and args.map:
        for kv in args.map.split(","):
            sid, spec = kv.split("=")
            parts = spec.split("|")
            kind = parts[0]
            src = Path(parts[1]) if len(parts) > 1 else Path(args.batch) / f"{sid}_r1.png"
            # dedub 版优先(零文字修复版)
            dedub = src.with_name(src.stem + "_dedub.png")
            src = dedub if dedub.exists() else src
            if kind == "static":
                f = copy_static(src, Path(args.out) / f"{sid}.png")
                print(f"[STATIC] {sid} <- {src.name} -> {f}")
            else:
                outs = slice_sheet(src, int(kind), Path(args.out) / sid,
                                   frame_h=args.frame_h)
                print(f"[SHEET ] {sid} {kind} 帧 <- {src.name} -> {len(outs)} 帧")
        return

    if args.sheet:
        outs = slice_sheet(Path(args.sheet), args.rows, Path(args.out),
                           frame_h=args.frame_h)
        print(f"[SHEET ] {len(outs)} 帧 -> {args.out}/frame_*.png")
    elif args.static:
        f = copy_static(Path(args.static), Path(args.out))
        print(f"[STATIC] -> {f}")
    else:
        ap.error("需要 --sheet / --static / --batch+--map")


if __name__ == "__main__":
    main()
