#!/usr/bin/env python3
"""Builds the jam build's own Godot project in publish/opengame/stage: luxel/ (no editor), a fresh project.godot,
the jam icon, the jam web page and one "Web Jam" export preset. Nothing else of this repo can reach the pack.
Run from the project root: python3 tools/opengame/stage_jam.py
"""
import os, re, shutil, subprocess

STAGE = os.environ.get("STAGE", "publish/opengame/stage") # export_jam.sh passes its own (a scratch trial)
HERE = "tools/opengame"

PROJECT = """config_version=5

[application]

config/name="Luxel"
config/version="1.0-jam"
run/main_scene="res://luxel/luxel.tscn"
config/icon="res://luxel/art/ui/jam_icon.png"
config/features=PackedStringArray("4.7", "GL Compatibility")

[audio]

general/default_playback_type.web=0

[display]

window/size/viewport_width=320
window/size/viewport_height=180
window/size/window_width_override=1280
window/size/window_height_override=720
window/stretch/mode="viewport"
window/stretch/scale_mode="integer"

[layer_names]

2d_physics/layer_1="walk"
2d_physics/layer_2="shots"

[rendering]

textures/canvas_textures/default_texture_filter=0
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
2d/snap/snap_2d_transforms_to_pixel=true
environment/defaults/default_clear_color=Color(0.050980393, 0.043137256, 0.11764706, 1)
textures/vram_compression/import_etc2_astc=true
"""


def jam_preset() -> str:
	"""The live "Web Jam" preset, renumbered to 0, keeping only its luxel/ excludes and pointing at the jam page."""
	text = open("export_presets.cfg").read()
	blocks = re.split(r"(?m)^(?=\[preset\.)", text)
	idx = None
	for b in blocks:
		m = re.match(r"\[preset\.(\d+)\]", b)
		if m and re.search(r'(?m)^name="Web Jam"$', b):
			idx = m.group(1)
	assert idx is not None, "no Web Jam preset in export_presets.cfg"
	head = next(b for b in blocks if b.startswith("[preset.%s]" % idx))
	opts = next(b for b in blocks if b.startswith("[preset.%s.options]" % idx))
	ex = re.search(r'(?m)^exclude_filter="(.*)"$', head).group(1)
	keep = [p.strip() for p in ex.split(",") if p.strip().startswith("luxel/")] + ["jam_web/*"]
	head = re.sub(r'(?m)^exclude_filter=".*"$', 'exclude_filter="%s"' % ", ".join(keep), head)
	head = re.sub(r'(?m)^include_filter=".*"$', 'include_filter="*.json, *.map"', head)
	head = re.sub(r'(?m)^export_path=".*"$', 'export_path=""', head)
	head = head.replace("[preset.%s]" % idx, "[preset.0]")
	opts = opts.replace("[preset.%s.options]" % idx, "[preset.0.options]")
	opts = re.sub(r'(?m)^html/custom_html_shell=".*"$', 'html/custom_html_shell="res://jam_web/shell.html"', opts)
	return head.rstrip() + "\n\n" + opts.rstrip() + "\n"


def main() -> None:
	os.makedirs(STAGE, exist_ok=True)
	# WIDE=1 (export_jam.sh): the wide look's 2x art twins ship too (luxel/art_wide/); else they stay out of the pack.
	wide = os.environ.get("WIDE") == "1"
	skip = ["--exclude", "editor/", "--exclude", ".DS_Store"] + ([] if wide else ["--exclude", "art_wide/"])
	subprocess.run(["rsync", "-a", "--delete"] + skip + ["luxel/", STAGE + "/luxel/"], check=True)
	subprocess.run(["rsync", "-a", "--delete", HERE + "/jam_web/", STAGE + "/jam_web/"], check=True)
	# Imports: reuse what the main project already imported for luxel/ (same res:// paths), so only new files import.
	if not os.path.isdir(STAGE + "/.godot/imported") and os.path.isdir(".godot/imported"):
		subprocess.run(["rsync", "-a", ".godot/imported/", STAGE + "/.godot/imported/"], check=True)
	open(STAGE + "/project.godot", "w").write(PROJECT)
	open(STAGE + "/export_presets.cfg", "w").write(jam_preset())
	outside = [n for n in os.listdir(STAGE) if n not in ("luxel", "jam_web", ".godot", "project.godot", "export_presets.cfg")]
	for n in outside:
		p = os.path.join(STAGE, n)
		shutil.rmtree(p) if os.path.isdir(p) else os.remove(p)
	refs = subprocess.run(["grep", "-rlE", r"res://(scripts|art|audio|scenes|icon)[/.]", STAGE + "/luxel",
		"--include=*.gd", "--include=*.tscn", "--include=*.tres", "--include=*.json", "--include=*.gdshader"],
		capture_output=True, text=True).stdout.split()
	print("staged %s (%d files outside luxel/ removed); luxel files naming paths outside luxel/: %d" % (STAGE, len(outside), len(refs)))
	for r in refs[:20]:
		print("  - " + r)


if __name__ == "__main__":
	main()
