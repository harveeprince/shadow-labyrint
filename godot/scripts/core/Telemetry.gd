class_name Telemetry
extends RefCounted

## Minimal, privacy-first, offline-safe anonymous gameplay telemetry for FATEHEX beta.
## Sends fire-and-forget HTTPS JSON pings to a Cloudflare Worker (no personal data, no ads SDK).
## Set ENDPOINT to your deployed Cloudflare Worker URL (e.g. "https://fatehex-telemetry.<user>.workers.dev/event").

const ENDPOINT: String = ""
const CFG_PATH: String = "user://telemetry.cfg"
const APP_VERSION: String = "0.7.0-beta"

static var _install_id: String = ""
static var _boot_sent: bool = false


static func _get_install_id() -> String:
	if _install_id != "":
		return _install_id
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(CFG_PATH) == OK:
		_install_id = str(cfg.get_value("t", "id", ""))
	if _install_id == "":
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.randomize()
		_install_id = "%08x-%08x" % [rng.randi(), rng.randi()]
		cfg.set_value("t", "id", _install_id)
		cfg.save(CFG_PATH)
	return _install_id


static func track_app_open(host: Node) -> void:
	if _boot_sent:
		return
	_boot_sent = true
	track(host, "app_open", { "mobile": OS.has_feature("mobile") })


static func track(host: Node, event_name: String, payload: Dictionary = {}) -> void:
	if ENDPOINT == "" or DisplayServer.get_name() == "headless":
		return
	if host == null or not host.is_inside_tree():
		return
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = 4.0
	host.add_child(req)
	req.request_completed.connect(func(_r: int, _code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
		if is_instance_valid(req):
			req.queue_free()
	)
	var body: Dictionary = {
		"id": _get_install_id(),
		"event": event_name,
		"v": APP_VERSION,
		"lang": Loc.get_lang(),
		"os": OS.get_name(),
		"data": payload
	}
	var headers: PackedStringArray = PackedStringArray(["Content-Type: application/json"])
	var err: Error = req.request(ENDPOINT, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK and is_instance_valid(req):
		req.queue_free()
