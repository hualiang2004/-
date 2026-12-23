class_name SaveFile
extends RefCounted
## 一个 JSON 存档。先写临时文件再替换，并保留上一份，写到一半断电也不会丢档。

## 玩法大改、旧存档接不上时加一，旧的当作没有。3 是从零造车。
const VERSION := 3

var _path: String


func _init(path: String) -> void:
	_path = path


func write(data: Dictionary) -> bool:
	data["version"] = VERSION
	var temporary := _path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	var written := file.get_error() == OK
	file.close()
	if not written:
		return false
	if FileAccess.file_exists(_path):
		DirAccess.rename_absolute(_path, _path + ".bak")
	return DirAccess.rename_absolute(temporary, _path) == OK


## 没有存档返回空字典；正式存档坏了就用上一份。oldest 是还认得的最老版本。
func read(oldest := VERSION) -> Dictionary:
	for path: String in [_path, _path + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary \
				and int(json.data.get("version", 0)) >= oldest:
			return json.data
	return {}


func erase() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_path + suffix):
			DirAccess.remove_absolute(_path + suffix)
