"""시험 프로젝트(dev)에 다른 모듈과 에셋의 사본을 넣는다. 원본은 읽기만 한다.
   python modules/market/tools/sync_dev.py
링크 대신 사본을 쓰는 까닭: Godot이 가져온 표시(.import)를 다른 모듈의 폴더에 쓰지 않게 하려고."""
import os, shutil, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parents[1]
ROOT = HERE.parents[1]
DEV = HERE / "dev"
SKIP_DIRS = {".godot", "dev", "tests", "tools", ".cache", "__pycache__", "node_modules", "shots"}
SKIP_EXT = {".blend", ".blend1", ".log", ".tmp"}


def copy(src: Path, dst: Path, skip=SKIP_DIRS) -> int:
    if not src.exists():
        return 0
    n = 0
    for base, dirs, files in os.walk(src):
        dirs[:] = [d for d in dirs if d not in skip and not d.startswith(".") and not (Path(base, d) / "project.godot").exists()]
        out = dst / Path(base).relative_to(src)
        for f in files:
            s, d = Path(base, f), out / f
            if s.suffix in SKIP_EXT:
                continue
            if d.exists() and d.stat().st_mtime >= s.stat().st_mtime and (d.stat().st_size == s.stat().st_size or s.suffix == ".import"):
                continue
            out.mkdir(parents=True, exist_ok=True)
            try:
                shutil.copy2(s, d)
                n += 1
            except OSError as e:  # 다른 작업이 쓰는 중이면 다음에 가져온다
                print("건너뜀:", s, e)
    return n


total = {}
for m in sorted((ROOT / "modules").iterdir()):
    if m.is_dir() and m.name != "market":
        total[f"modules/{m.name}"] = copy(m, DEV / "modules" / m.name)
for a in sorted((ROOT / "assets").iterdir()):
    if a.is_dir():
        total[f"assets/{a.name}"] = copy(a, DEV / "assets" / a.name)
total["addons"] = copy(ROOT / "game" / "addons", DEV / "addons", set())
total["character"] = copy(ROOT / "game" / "assets" / "character", DEV / "assets" / "character")
# 가져온 뒤 고치는 스크립트는 game에 있다. 시험 프로젝트에도 같은 자리에 둔다
post = ROOT / "game" / "scripts" / "character" / "vrm_post_import.gd"
if post.exists():
    (DEV / "scripts" / "character").mkdir(parents=True, exist_ok=True)
    shutil.copy2(post, DEV / "scripts" / "character" / post.name)

link = DEV / "modules" / "market"
if not link.exists():
    subprocess.run(["cmd", "/c", "mklink", "/J", str(link), str(HERE)], check=True)
print({k: v for k, v in total.items() if v} or "바뀐 것이 없습니다")
