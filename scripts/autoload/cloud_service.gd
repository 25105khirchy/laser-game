extends Node
## Communication avec le backend cloud (Supabase REST / PostgREST) via HTTPRequest.
## - submit_score() appelle la fonction SQL RPC "submit_score" (validation côté serveur).
## - fetch_leaderboard() lit la vue "leaderboard" (meilleur run par pseudo).
## - Hors ligne : les scores sont mis en file d'attente (user://) et renvoyés plus tard,
##   et un classement local est affiché à la place.
## Autoload "CloudService".

signal leaderboard_received(entries: Array, sort_key: String, online: bool)
signal score_submitted(ok: bool, message: String)

const PENDING_PATH := "user://pending_scores.json"
const LOCAL_PATH := "user://local_scores.json"
const SORT_KEYS := ["score", "doors", "survival_time", "shots", "clicks"]
const ASCENDING_KEYS := ["shots", "clicks"]   # moins = plus efficace (score > 0 exigé)

var _pending: Array = []


func is_configured() -> bool:
	return CloudConfig.SUPABASE_URL != "" and CloudConfig.SUPABASE_ANON_KEY != ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pending = _load_json(PENDING_PATH)
	if is_configured() and not _pending.is_empty():
		flush_pending.call_deferred()


# ------------------------------------------------------------------ API publique

func submit_score(summary: Dictionary) -> void:
	var entry := summary.duplicate()
	entry["created_at"] = Time.get_datetime_string_from_system(true)
	_save_local(entry)
	if not is_configured():
		score_submitted.emit(false, "Hors ligne : score enregistré localement")
		return
	var res := await _request(HTTPClient.METHOD_POST, "/rest/v1/rpc/submit_score", _rpc_body(entry))
	if res.ok:
		score_submitted.emit(true, "Score envoyé au classement")
		flush_pending()
	elif res.retry:
		_pending.append(entry)
		_save_json(PENDING_PATH, _pending)
		score_submitted.emit(false, "Réseau indisponible : envoi différé (%s)" % res.error)
	else:
		score_submitted.emit(false, "Score refusé par le serveur (%s)" % res.error)


func fetch_leaderboard(sort_key := "score", limit := 50) -> void:
	if sort_key not in SORT_KEYS:
		sort_key = "score"
	if not is_configured():
		leaderboard_received.emit(_local_sorted(sort_key, limit), sort_key, false)
		return
	var ascending := sort_key in ASCENDING_KEYS
	var direction := "asc" if ascending else "desc"
	var path := "/rest/v1/leaderboard?select=pseudo,score,doors,shots,clicks,survival_time,created_at&order=%s.%s,score.desc&limit=%d" % [sort_key, direction, limit]
	if ascending:
		path += "&score=gt.0"
	var res := await _request(HTTPClient.METHOD_GET, path, "")
	if res.ok and res.data is Array:
		leaderboard_received.emit(res.data, sort_key, true)
	else:
		leaderboard_received.emit(_local_sorted(sort_key, limit), sort_key, false)


func flush_pending() -> void:
	if not is_configured() or _pending.is_empty():
		return
	var remaining: Array = []
	for entry in _pending:
		var res := await _request(HTTPClient.METHOD_POST, "/rest/v1/rpc/submit_score", _rpc_body(entry))
		if not res.ok and res.retry:
			remaining.append(entry)
	_pending = remaining
	_save_json(PENDING_PATH, _pending)


# ------------------------------------------------------------------ HTTP

func _headers() -> PackedStringArray:
	return PackedStringArray([
		"apikey: " + CloudConfig.SUPABASE_ANON_KEY,
		"Authorization: Bearer " + CloudConfig.SUPABASE_ANON_KEY,
		"Content-Type: application/json",
		"Accept: application/json",
	])


## Une HTTPRequest par appel => requêtes parallèles possibles, nettoyage automatique.
func _request(method: int, path: String, body: String) -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = CloudConfig.REQUEST_TIMEOUT
	add_child(req)
	var err := req.request(CloudConfig.SUPABASE_URL + path, _headers(), method, body)
	if err != OK:
		req.queue_free()
		return {"ok": false, "retry": true, "error": "request %d" % err, "data": null}
	var out: Array = await req.request_completed
	req.queue_free()
	var result: int = out[0]
	var code: int = out[1]
	var raw: PackedByteArray = out[3]
	if result != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "retry": true, "error": "result %d" % result, "data": null}
	var data: Variant = null
	var text := raw.get_string_from_utf8()
	if text != "":
		data = JSON.parse_string(text)
	# 4xx = rejeté par le serveur (validation) : inutile de réessayer
	return {"ok": code >= 200 and code < 300, "retry": code >= 500, "error": "HTTP %d" % code, "data": data}


func _rpc_body(entry: Dictionary) -> String:
	return JSON.stringify({
		"p_pseudo": entry.get("pseudo", "???"),
		"p_score": entry.get("score", 0),
		"p_doors": entry.get("doors", 0),
		"p_rooms": entry.get("rooms", 0),
		"p_shots": entry.get("shots", 0),
		"p_clicks": entry.get("clicks", 0),
		"p_survival_time": entry.get("survival_time", 0.0),
		"p_client_version": CloudConfig.CLIENT_VERSION,
	})


# ------------------------------------------------------------------ Local

func _save_local(entry: Dictionary) -> void:
	var all := _load_json(LOCAL_PATH)
	all.append(entry)
	all.sort_custom(func(a, b): return a.get("score", 0) > b.get("score", 0))
	_save_json(LOCAL_PATH, all.slice(0, 100))


func _local_sorted(sort_key: String, limit: int) -> Array:
	var all := _load_json(LOCAL_PATH)
	if sort_key in ASCENDING_KEYS:
		all = all.filter(func(e): return e.get("score", 0) > 0)
		all.sort_custom(func(a, b): return a.get(sort_key, 0) < b.get(sort_key, 0))
	else:
		all.sort_custom(func(a, b): return a.get(sort_key, 0) > b.get(sort_key, 0))
	return all.slice(0, limit)


func _load_json(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Array else []


func _save_json(path: String, data: Array) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
