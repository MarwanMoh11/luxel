#!/usr/bin/env python3
"""Origin check for the OpenGame jam build: nothing in the shipped files may predate the jam.

Compares every file under the given roots against the repo tree at the last commit before the jam opened
(BASE, 2026-10-23). Fails on (1) a byte-identical file (any path), (2) a script/shader/scene whose
non-trivial lines largely match pre-jam source, or a run of RUN_MAX+ consecutive matching lines.
Usage: python3 tools/opengame/origin_check.py [--base <rev>] [--quiet] <root> [<root> ...]
"""
import hashlib, os, re, subprocess, sys

BASE = "06003c5"
TEXT_EXT = (".gd", ".gdshader", ".tscn", ".tres", ".html", ".js", ".cfg", ".godot", ".py")
RUN_MAX = 4          # this many consecutive non-trivial matching lines fails a file
FRAC_MAX = 0.12      # share of non-trivial lines matching pre-jam source
FRAC_MIN_LINES = 6   # ...counted only once at least this many lines match

def git(*a: str) -> bytes:
	return subprocess.run(["git", *a], check=True, capture_output=True).stdout

def norm(line: str) -> str:
	line = line.split("#", 1)[0] if not line.lstrip().startswith(("\"", "'")) else line
	return re.sub(r"\s+", " ", line).strip()

def trivial(n: str) -> bool:
	if len(n) < 14: return True
	if re.fullmatch(r"(return|pass|else:|break|continue|queue_redraw\(\)|super\(\)|[\]\)\}]+,?)", n): return True
	if re.fullmatch(r"(extends|class_name) \w+", n): return True
	if GENERIC.fullmatch(n): return True
	return False

# Engine boilerplate any Godot script repeats: virtual callbacks, visibility toggles, literal declarations.
GENERIC = re.compile(r"(static )?func _(ready|process|physics_process|draw|input|unhandled_input|unhandled_key_input|enter_tree|exit_tree|notification)\(.*"
	r"|func (open|close|reset|clear)\(\) -> void:"
	r"|process_mode = (Node\.)?PROCESS_MODE_\w+|visible = (true|false)|if not visible:|get_viewport\(\)\.set_input_as_handled\(\)"
	r"|(var|const) \w+(: \w+)? :?= (Vector2(i)?\.ZERO|Vector2(i)?\(0, 0\)|-?[0-9.]+|true|false|\"\"|\[\]|\{\}|null|PackedVector2Array\(\))"
	r"|z_index = -?\d+|set_process\((true|false)\)|queue_free\(\)"
	# Godot's web template boilerplate (the engine's own default shell) and bare JS scaffolding.
	r"|<!DOCTYPE html>|<html lang=\"en\">|<meta charset=\"utf-8\">|.*\$GODOT_\w+.*|\(function \(\) \{|\}, function \(err\) \{"
	r"|const engine = new Engine\(Object\.assign\(\{\}, GODOT_CONFIG, \{|canvas: canvas,|const exe = GODOT_CONFIG\['executable'\];|'use strict';")

def main() -> int:
	args = sys.argv[1:]
	base, quiet = BASE, False
	if "--base" in args:
		i = args.index("--base"); base = args[i + 1]; del args[i:i + 2]
	if "--quiet" in args:
		args.remove("--quiet"); quiet = True
	roots = args or ["luxel"]
	old_blobs: dict[str, str] = {}
	old_text: set[str] = set()
	for row in git("ls-tree", "-r", base).decode().splitlines():
		meta, path = row.split("\t", 1)
		sha = meta.split()[2]
		old_blobs.setdefault(sha, path)
		if path.endswith((".gd", ".gdshader", ".html", ".js")):
			for ln in git("cat-file", "-p", sha).decode("utf-8", "replace").splitlines():
				n = norm(ln)
				if not trivial(n): old_text.add(n)
	files: list[str] = []
	for r in roots:
		if os.path.isfile(r): files.append(r); continue
		for d, _, fs in os.walk(r):
			if "/.godot" in d or d.endswith(".godot"): continue
			files += [os.path.join(d, f) for f in fs if not f.endswith((".import", ".uid"))]
	bad: list[str] = []
	for f in sorted(files):
		data = open(f, "rb").read()
		sha = hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()
		if sha in old_blobs:
			bad.append(f"{f}: identical to pre-jam {old_blobs[sha]}"); continue
		if not f.endswith(TEXT_EXT): continue
		lines = [norm(l) for l in data.decode("utf-8", "replace").splitlines()]
		lines = [n for n in lines if not trivial(n)]
		if not lines: continue
		hit = [n in old_text for n in lines]
		run = best = 0
		for h in hit:
			run = run + 1 if h else 0; best = max(best, run)
		m = sum(hit)
		frac = m / len(lines)
		if best >= RUN_MAX or (m >= FRAC_MIN_LINES and frac > FRAC_MAX):
			bad.append(f"{f}: {m}/{len(lines)} lines ({frac:.0%}) match pre-jam source, longest run {best}")
	for b in bad: print("  - " + b)
	print(("ORIGIN CHECK FAIL" if bad else "ORIGIN CHECK PASS") + f": files={len(files)} flagged={len(bad)} base={base}")
	return 1 if bad else 0

if __name__ == "__main__":
	sys.exit(main())
