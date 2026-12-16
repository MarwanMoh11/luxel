class_name LxDemoFeedback
extends RefCounted
## Demo FEEDBACK button (SHIP-2/3, BOSS-1/2): opens the tester form with a short summary of this save as URL
## parameters (Tally hidden fields; the field names are in docs/fullgame/compete/work/WP1.md). Numbers only, no
## names. The form is Marwan's to make: swap FORM_URL for its link (keep the ? out; params are appended).

const FORM_URL: String = "https://discord.gg/XD4Pkkz7uR"   # the Luxel Discord invite (a Tally form link also works)
const MAX_PARAMS: int = 1500           # characters of the query string (decoded) the summary may use
const VERSION_FALLBACK: String = "0.1.0-demo"

static var last_url: String = ""       # tests read it; headless runs never open a browser


static func version() -> String:
	var v: String = str(ProjectSettings.get_setting("application/config/version", ""))
	return v if not v.is_empty() else VERSION_FALLBACK


## The fields sent with the form, in order (each value already short). `src` = title / pause / end.
static func fields(src: String) -> Array[Array]:
	var out: Array[Array] = [["build", version()], ["src", src]]
	var st: LxGameState = Lx.state
	var dv: Dictionary = LxPlaytestLog.demo_vars() if st != null else {}
	var mins: float = st.play_time_s / 60.0 if st != null else 0.0
	out.append(["mins", "%.1f" % mins])
	out.append(["deaths", str(st.deaths if st != null else 0)])
	out.append(["os", "%s%s" % [OS.get_name(), "-web" if OS.has_feature("web") else ""]])
	if st != null and not st.region_id.is_empty():
		out.append(["last", st.region_id])
	out.append(["end", "1" if st != null and bool(st.story_flags.get(LxDemo.FLAG_END, false)) else "0"])
	var br: PackedStringArray = PackedStringArray()
	if st != null:
		for k: Variant in st.boss_retries.keys():
			br.append("%s:%d" % [str(k), int(st.boss_retries[k])])
		for b: Variant in st.defeated_bosses:
			br.append("%s:won" % str(b))
	if not br.is_empty():
		out.append(["bosses", ",".join(br)])
	var ms: Variant = dv.get("ms", {})
	if ms is Dictionary and not (ms as Dictionary).is_empty():
		var mp: PackedStringArray = PackedStringArray()
		for k: Variant in (ms as Dictionary).keys():
			mp.append("%s:%d" % [str(k), int(float((ms as Dictionary)[k]))])
		out.append(["ms", ",".join(mp)])
	out.append(["rooms", rooms_field()])
	return out


## Per room: id:seconds:deaths:pip_acts[:caught], longest first. Rooms under 5 s are left out.
static func rooms_field(limit: int = 900) -> String:
	if Lx.state == null:
		return ""
	var tot: Dictionary = LxPlaytestLog.room_totals()
	var rows: Array[Array] = []
	for k: Variant in Lx.state.zone_times.keys():
		var key: String = str(k)
		var secs: float = float(Lx.state.zone_times[k])
		if secs < 5.0:
			continue
		var reg: String = key.substr(2) if key.begins_with("1:") else key
		rows.append([reg, secs])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	var parts: PackedStringArray = PackedStringArray()
	var used: int = 0
	for r: Array in rows:
		var tv: Variant = tot.get(str(r[0]))
		var t: Dictionary = tv as Dictionary if tv is Dictionary else {}
		var s: String = "%s:%d:%d:%d" % [str(r[0]), int(float(r[1])), int(t.get("d", 0)), int(t.get("a", 0))]
		if int(t.get("c", 0)) > 0:
			s += ":%d" % int(t.get("c", 0))
		if used + s.length() + 1 > limit:
			break
		parts.append(s)
		used += s.length() + 1
	return ",".join(parts)


static func summary_text() -> String:
	var lines: PackedStringArray = PackedStringArray()
	for f: Array in fields("file"):
		lines.append("%s=%s" % [str(f[0]), str(f[1])])
	return "\n".join(lines) + "\n"


## The save summary as an encoded query string (what a Tally form takes as hidden fields).
static func query(src: String) -> String:
	var q: PackedStringArray = PackedStringArray()
	var used: int = 0
	for f: Array in fields(src):
		var val: String = str(f[1])
		var room: int = MAX_PARAMS - used - str(f[0]).length() - 2
		if room <= 0:
			break
		if val.length() > room:
			val = val.substr(0, room)
		used += str(f[0]).length() + val.length() + 2
		q.append("%s=%s" % [str(f[0]), val.uri_encode()])
	return "&".join(q)


## A Tally form gets the summary as parameters; any other link (the Discord invite) opens as it is, and the summary
## goes to the clipboard and the log file.
static func build_url(src: String) -> String:
	if not FORM_URL.contains("tally.so"):
		return FORM_URL
	return FORM_URL + ("&" if FORM_URL.contains("?") else "?") + query(src)


## Opens the link in the browser (desktop: OS.shell_open; web: a new tab). Returns the URL.
static func open_form(src: String) -> String:
	var url: String = build_url(src)
	last_url = url
	LxPlaytestLog.note("feedback", {"src": src, "len": url.length()})
	if LxPlaytestLog.current != null:
		LxPlaytestLog.current.write_summary_file()
	if DisplayServer.get_name() == "headless":
		return url
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.open('%s', '_blank')" % url.replace("'", "%27"))
	else:
		OS.shell_open(url)
		DisplayServer.clipboard_set(summary_text())
	if Lx.ui != null and Lx.ui.has_method("show_notice"):
		Lx.ui.call("show_notice", "DEMO_FEEDBACK_OPENED", 3.0)
	return url
