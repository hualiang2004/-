"""把安装包里没压的贴图压一遍：slim_apk.py 进 出。只是换个存法，解出来一个字节都不差。

Godot 把 .ctex 原样放进安装包，可手机贴图（ASTC）压得动一半。不压的条目按 4 字节对齐，出来的包要重新签名。
"""
import sys
import zipfile

ALIGN = 0xD935  # 安卓约定的对齐填充编号


def pad(offset, name):
	"""让文件内容从 4 的倍数开始要垫的那一段。"""
	short = -(offset + 30 + len(name.encode()) + 6) % 4
	return ALIGN.to_bytes(2, "little") + (2 + short).to_bytes(2, "little") + (4).to_bytes(2, "little") + b"\0" * short


def main(source, target):
	with zipfile.ZipFile(source) as old, zipfile.ZipFile(target, "w") as new:
		for entry in old.infolist():
			if entry.filename.startswith("META-INF/") and entry.filename.endswith((".SF", ".RSA", ".MF")):
				continue
			info = zipfile.ZipInfo(entry.filename, entry.date_time)
			info.external_attr = entry.external_attr
			packed = entry.compress_type != zipfile.ZIP_STORED or entry.filename.endswith(".ctex")
			info.compress_type = zipfile.ZIP_DEFLATED if packed else zipfile.ZIP_STORED
			if not packed:
				info.extra = pad(new.fp.tell(), entry.filename)
			new.writestr(info, old.read(entry), compresslevel=9)
	with zipfile.ZipFile(source) as old, zipfile.ZipFile(target) as new:
		for entry in new.infolist():
			assert old.getinfo(entry.filename).CRC == entry.CRC, entry.filename


main(*sys.argv[1:])
