extends RefCounted
class_name SaveCrypto
## セーブデータの暗号化と改ざん検知(AES-256-CBC + HMAC-SHA256 / Encrypt-then-MAC)。
##   - 通常のメモ帳やバイナリエディタでの書き換え・値改ざん・別ファイルへのすり替えを検知して拒否する。
##   - ENCRYPT_ENABLED を false にすると暗号化だけオフにできる(HMAC 改ざん検知は有効のまま)。
##   - 旧バージョンの平文セーブを引き継ぎたい場合のみ ALLOW_LEGACY_PLAINTEXT を true にする
##     (既定は false: 平文ファイルへの差し替えによる改ざんを防止)。
##   - 本番リリース前には _SECRET_PARTS を作品固有の秘密値に変更し、PCK 暗号化と併用するとより強固。

const ENCRYPT_ENABLED : bool = true
const ALLOW_LEGACY_PLAINTEXT : bool = false

const _MAGIC : PackedByteArray = [0x49, 0x47, 0x4E, 0x49, 0x54, 0x45, 0x53, 0x56] # "IGNITESV"
const _FORMAT_VERSION : int = 1
const _FLAG_ENCRYPTED : int = 1
const _IV_SIZE : int = 16
const _MAC_SIZE : int = 32
const _HEADER_SIZE : int = 8 + 1 + 1 + _IV_SIZE # magic(8) + ver(1) + flags(1) + iv(16)
const MAX_SAVE_BYTES : int = 32 * 1024 * 1024

## 鍵生成用のシード(リリース前に固有の値へ変更可能)
const _SECRET_PARTS : PackedStringArray = [
	"IGNITE-SHOUKAKU",
	"9f4c2a8e7b1d6035",
	"PHOENIX-BASTION-VESPA",
	"v1-save-integrity",
]

static var _enc_key_cache : PackedByteArray = PackedByteArray()
static var _mac_key_cache : PackedByteArray = PackedByteArray()

static func _derive_key(purpose : String) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	for part in _SECRET_PARTS:
		ctx.update(part.to_utf8_buffer())
		ctx.update(":".to_utf8_buffer())
	ctx.update(purpose.to_utf8_buffer())
	return ctx.finish()

static func _enc_key() -> PackedByteArray:
	if _enc_key_cache.is_empty():
		_enc_key_cache = _derive_key("aes-256-cbc-enc")
	return _enc_key_cache

static func _mac_key() -> PackedByteArray:
	if _mac_key_cache.is_empty():
		_mac_key_cache = _derive_key("hmac-sha256-auth")
	return _mac_key_cache

static func _resolve_scope(path : String, scope : String) -> String:
	return scope if scope != "" else path.get_file()

static func _pkcs7_pad(data : PackedByteArray) -> PackedByteArray:
	var pad := 16 - (data.size() % 16)
	var out := data.duplicate()
	var old_size := out.size()
	out.resize(old_size + pad)
	for i in pad:
		out[old_size + i] = pad
	return out

static func _pkcs7_unpad(data : PackedByteArray) -> PackedByteArray:
	if data.is_empty() or (data.size() % 16) != 0:
		return PackedByteArray()
	var pad := int(data[data.size() - 1])
	if pad < 1 or pad > 16 or pad > data.size():
		return PackedByteArray()
	for i in pad:
		if int(data[data.size() - 1 - i]) != pad:
			return PackedByteArray()
	return data.slice(0, data.size() - pad)

static func _compute_mac(header : PackedByteArray, scope : String, body : PackedByteArray) -> PackedByteArray:
	var hmac := HMACContext.new()
	if hmac.start(HashingContext.HASH_SHA256, _mac_key()) != OK:
		return PackedByteArray()
	hmac.update(header)
	var scope_bytes := scope.to_utf8_buffer()
	var scope_len := PackedByteArray()
	scope_len.resize(4)
	scope_len.encode_u32(0, scope_bytes.size())
	hmac.update(scope_len)
	hmac.update(scope_bytes)
	hmac.update(body)
	return hmac.finish()

static func _mac_equals(a : PackedByteArray, b : PackedByteArray) -> bool:
	if a.size() != _MAC_SIZE or b.size() != _MAC_SIZE:
		return false
	var diff := 0
	for i in _MAC_SIZE:
		diff |= int(a[i]) ^ int(b[i])
	return diff == 0

static func _has_magic(raw : PackedByteArray) -> bool:
	if raw.size() < _MAGIC.size():
		return false
	for i in _MAGIC.size():
		if raw[i] != _MAGIC[i]:
			return false
	return true

## バイト列を暗号化・署名してエンベロープ化する
static func seal(payload : PackedByteArray, scope : String, encrypt : bool = ENCRYPT_ENABLED) -> PackedByteArray:
	var crypto := Crypto.new()
	var iv := crypto.generate_random_bytes(_IV_SIZE)
	var flags := _FLAG_ENCRYPTED if encrypt else 0
	var body : PackedByteArray
	if encrypt:
		var aes := AESContext.new()
		if aes.start(AESContext.MODE_CBC_ENCRYPT, _enc_key(), iv) != OK:
			return PackedByteArray()
		body = aes.update(_pkcs7_pad(payload))
		aes.finish()
	else:
		body = payload
	var header := PackedByteArray()
	header.append_array(_MAGIC)
	header.append(_FORMAT_VERSION)
	header.append(flags)
	header.append_array(iv)
	var mac := _compute_mac(header, scope, body)
	if mac.size() != _MAC_SIZE:
		return PackedByteArray()
	var out := PackedByteArray()
	out.append_array(header)
	out.append_array(body)
	out.append_array(mac)
	return out

## エンベロープの署名を検証し、必要なら復号して元のバイト列を返す。
## 戻り値: {"ok": bool, "data": PackedByteArray, "legacy": bool}
static func unseal(raw : PackedByteArray, scope : String) -> Dictionary:
	if not _has_magic(raw):
		return {"ok": false, "data": PackedByteArray(), "legacy": true}
	if raw.size() < _HEADER_SIZE + _MAC_SIZE:
		return {"ok": false, "data": PackedByteArray(), "legacy": false}
	var version := int(raw[8])
	var flags := int(raw[9])
	if version != _FORMAT_VERSION or (flags & ~_FLAG_ENCRYPTED) != 0:
		return {"ok": false, "data": PackedByteArray(), "legacy": false}
	var header := raw.slice(0, _HEADER_SIZE)
	var body := raw.slice(_HEADER_SIZE, raw.size() - _MAC_SIZE)
	var tag := raw.slice(raw.size() - _MAC_SIZE, raw.size())
	var expected := _compute_mac(header, scope, body)
	if not _mac_equals(tag, expected):
		return {"ok": false, "data": PackedByteArray(), "legacy": false}
	if (flags & _FLAG_ENCRYPTED) != 0:
		if body.is_empty() or (body.size() % 16) != 0:
			return {"ok": false, "data": PackedByteArray(), "legacy": false}
		var iv := raw.slice(10, 10 + _IV_SIZE)
		var aes := AESContext.new()
		if aes.start(AESContext.MODE_CBC_DECRYPT, _enc_key(), iv) != OK:
			return {"ok": false, "data": PackedByteArray(), "legacy": false}
		var padded := aes.update(body)
		aes.finish()
		var plain := _pkcs7_unpad(padded)
		if plain.is_empty() and padded.size() > 16:
			return {"ok": false, "data": PackedByteArray(), "legacy": false}
		return {"ok": true, "data": plain, "legacy": false}
	return {"ok": true, "data": body, "legacy": false}

## バイト列を暗号化・署名してファイルに保存する
static func save_bytes(path : String, payload : PackedByteArray, scope : String = "") -> Error:
	var sealed := seal(payload, _resolve_scope(path, scope))
	if sealed.is_empty():
		return ERR_CANT_CREATE
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(sealed)
	return OK

## 暗号化・署名済みファイルを検証・復号して読み込む。
## 戻り値: {"ok": bool, "data": PackedByteArray, "err": Error, "legacy": bool}
static func load_bytes(path : String, scope : String = "", max_bytes : int = MAX_SAVE_BYTES) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "data": PackedByteArray(), "err": ERR_FILE_NOT_FOUND, "legacy": false}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "data": PackedByteArray(), "err": FileAccess.get_open_error(), "legacy": false}
	if file.get_length() > max_bytes:
		push_warning("SaveCrypto: ファイルサイズ上限を超えています: %s" % path)
		return {"ok": false, "data": PackedByteArray(), "err": ERR_FILE_CORRUPT, "legacy": false}
	var raw := file.get_buffer(file.get_length())
	var res := unseal(raw, _resolve_scope(path, scope))
	if res["ok"]:
		return {"ok": true, "data": res["data"], "err": OK, "legacy": false}
	if res["legacy"] and ALLOW_LEGACY_PLAINTEXT:
		return {"ok": true, "data": raw, "err": OK, "legacy": true}
	push_warning("SaveCrypto: セーブデータの改ざんまたは破損を検知しました: %s" % path)
	return {"ok": false, "data": PackedByteArray(), "err": ERR_FILE_CORRUPT, "legacy": bool(res["legacy"])}

## ConfigFile を暗号化・署名して保存する
static func save_config(config : ConfigFile, path : String, scope : String = "") -> Error:
	return save_bytes(path, config.encode_to_text().to_utf8_buffer(), scope)

## ConfigFile を検証・復号して読み込む(改ざん・破損時は ERR_FILE_CORRUPT を返す)
static func load_config(config : ConfigFile, path : String, scope : String = "") -> Error:
	var res := load_bytes(path, scope)
	if not res["ok"]:
		return res["err"]
	var text := (res["data"] as PackedByteArray).get_string_from_utf8()
	var err := config.parse(text)
	if err != OK:
		push_warning("SaveCrypto: セーブデータの構文が不正です: %s" % path)
		return ERR_FILE_CORRUPT
	if res["legacy"]:
		save_config(config, path, scope) # 旧平文セーブを引き継いだら即座に暗号化・署名形式へ移行する
	return OK
