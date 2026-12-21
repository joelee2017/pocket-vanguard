extends Node
## 雙語切換與本地化系統（Autoload: L10n）
## 讀取 res://locale/strings.tsv（key\tzh\ten），支援具名佔位 {name}、語言記憶與即時切換訊號。

signal language_changed(new_lang: String)

const TABLE_PATH: String = "res://locale/strings.tsv"
const SAVE_PATH: String = "user://save_data.cfg"

var lang: String = "zh"
var _entries: Dictionary = {}  ## key -> {"zh": String, "en": String}


func _enter_tree() -> void:
	_load_table()
	_load_language()


func _load_table() -> void:
	_entries.clear()
	if not FileAccess.file_exists(TABLE_PATH):
		if OS.is_debug_build():
			push_warning("L10n table not found: %s" % TABLE_PATH)
		return
	var f := FileAccess.open(TABLE_PATH, FileAccess.READ)
	if not f:
		return
	var first := true
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		if first:
			first = false
			if line.begins_with("key\t"):
				continue
		var cols := line.split("\t", true)
		if cols.size() < 2:
			continue
		var k := cols[0].strip_edges()
		var zh_val := cols[1].replace("\\n", "\n")
		var en_val := cols[2].replace("\\n", "\n") if cols.size() >= 3 else zh_val
		if en_val.is_empty():
			en_val = zh_val
		_entries[k] = {"zh": zh_val, "en": en_val}


func _load_language() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK and cfg.has_section_key("locale", "lang"):
		var saved := str(cfg.get_value("locale", "lang", "zh"))
		if saved == "zh" or saved == "en":
			lang = saved
			return
	# 首次啟動依瀏覽器／系統語系自動判斷
	var detected := ""
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		detected = str(JavaScriptBridge.eval("navigator.language || ''"))
	else:
		detected = OS.get_locale()
	lang = "zh" if detected.to_lower().begins_with("zh") else "en"


func set_language(new_lang: String) -> void:
	if new_lang != "zh" and new_lang != "en":
		return
	if lang == new_lang:
		return
	lang = new_lang
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("locale", "lang", lang)
	cfg.save(SAVE_PATH)
	language_changed.emit(lang)


func toggle_language() -> void:
	set_language("en" if lang == "zh" else "zh")


func t(key: String, params: Dictionary = {}) -> String:
	var text := key
	if _entries.has(key):
		var row: Dictionary = _entries[key]
		text = str(row.get(lang, row.get("zh", key)))
		if text.is_empty():
			text = str(row.get("zh", key))
	elif OS.is_debug_build() and not key.is_empty():
		push_warning("Missing L10n key: %s" % key)
	for p_key in params.keys():
		text = text.replace("{%s}" % str(p_key), str(params[p_key]))
	return text
