extends Node

## Real-time UDP bridge + Auto-start Lifecycle Manager for Python MediaPipe Hands CV Engine.

signal action_received(action_code: String, confidence: float, is_sustained: bool, payload: Dictionary)
signal connection_changed(connected: bool)
signal preview_updated(texture: ImageTexture)
signal camera_status_changed(status: String, message: String)

const LISTEN_PORT := 5055
const PREVIEW_PORT := 5056
const CONTROL_PORT := 5057
const TIMEOUT_SEC := 2.5

var udp := PacketPeerUDP.new()
var preview_udp := PacketPeerUDP.new()
var ctrl_udp := PacketPeerUDP.new()

var is_listening: bool = false
var is_preview_listening: bool = false
var is_cv_connected: bool = false
var last_packet_time: float = -10.0

var last_action: String = "IDLE"
var last_vi_name: String = "Thế thủ"
var last_confidence: float = 0.0
var last_mode: String = "hands"
var last_arch: String = "hands_21pt"
var last_fps: float = 0.0
var last_latency_ms: float = 0.0
var active_sustained_action: String = "IDLE"
var camera_status_msg: String = "Đang khởi động camera..."
var has_camera_error: bool = false

var preview_image := Image.new()
var preview_texture: ImageTexture = null
var _cv_pid: int = -1


func _ready() -> void:
	var err := udp.bind(LISTEN_PORT, "127.0.0.1")
	if err == OK:
		is_listening = true
		print("[CVReceiver] Listening for Python CV UDP packets on 127.0.0.1:%d" % LISTEN_PORT)
	else:
		push_warning("[CVReceiver] Could not bind UDP port %d (err=%d)" % [LISTEN_PORT, err])

	var perr := preview_udp.bind(PREVIEW_PORT, "127.0.0.1")
	if perr == OK:
		is_preview_listening = true

	ctrl_udp.connect_to_host("127.0.0.1", CONTROL_PORT)
	_auto_start_cv_engine()


func _auto_start_cv_engine() -> void:
	var project_root := ProjectSettings.globalize_path("res://").simplify_path()
	var repo_root := project_root.get_base_dir()
	var cv_dir := repo_root.path_join("cv_engine")
	var script_path := cv_dir.path_join("realtime_controller.py")

	if not FileAccess.file_exists(script_path):
		camera_status_msg = "Không tìm thấy cv_engine — Dùng Bàn phím"
		has_camera_error = true
		camera_status_changed.emit("NO_SCRIPT", camera_status_msg)
		return

	var venv_python := cv_dir.path_join(".venv").path_join("Scripts").path_join("python.exe")
	var python_exe := venv_python if FileAccess.file_exists(venv_python) else "python"

	var args := PackedStringArray([script_path, "--embedded"])
	_cv_pid = OS.create_process(python_exe, args, false)
	if _cv_pid > 0:
		print("[CVReceiver] Auto-started MediaPipe Hands CV Engine (PID=%d)" % _cv_pid)
		camera_status_msg = "Đang bật webcam MediaPipe Hands..."
	else:
		camera_status_msg = "Không thể khởi chạy Python CV — Dùng Bàn phím"
		has_camera_error = true
		camera_status_changed.emit("LAUNCH_FAILED", camera_status_msg)


func send_control_command(cmd: String) -> void:
	ctrl_udp.put_packet(cmd.to_utf8_buffer())


func _process(_delta: float) -> void:
	if is_preview_listening:
		while preview_udp.get_available_packet_count() > 0:
			var pkt := preview_udp.get_packet()
			# Keep only the newest frame if multiple arrived
			if preview_udp.get_available_packet_count() > 0:
				continue
			if preview_image.load_jpg_from_buffer(pkt) == OK:
				if preview_texture == null:
					preview_texture = ImageTexture.create_from_image(preview_image)
				else:
					preview_texture.update(preview_image)
				preview_updated.emit(preview_texture)

	if not is_listening:
		return

	var now := Time.get_ticks_msec() / 1000.0
	while udp.get_available_packet_count() > 0:
		var pkt := udp.get_packet()
		var text := pkt.get_string_from_utf8()
		var parsed = JSON.parse_string(text)
		if typeof(parsed) != TYPE_DICTIONARY:
			continue
		var data: Dictionary = parsed

		var status_str: String = str(data.get("status", "OK"))
		if status_str == "NO_CAMERA":
			has_camera_error = true
			is_cv_connected = false
			active_sustained_action = "IDLE"
			camera_status_msg = str(data.get("message", "Không tìm thấy webcam — Đang chơi bằng Bàn phím"))
			connection_changed.emit(false)
			camera_status_changed.emit("NO_CAMERA", camera_status_msg)
			continue

		has_camera_error = false
		last_packet_time = now
		if not is_cv_connected:
			is_cv_connected = true
			camera_status_msg = "Webcam MediaPipe Hands đang hoạt động"
			connection_changed.emit(true)
			camera_status_changed.emit("OK", camera_status_msg)

		var act: String = str(data.get("action", "IDLE"))
		var conf: float = float(data.get("confidence", 0.0))
		var sustained: bool = bool(data.get("sustained", false))
		var triggered: bool = bool(data.get("triggered", false))

		last_action = act
		last_vi_name = str(data.get("vi_name", act))
		last_confidence = conf
		last_mode = str(data.get("mode", last_mode))
		last_arch = str(data.get("arch", last_arch))
		last_fps = float(data.get("fps", last_fps))
		last_latency_ms = float(data.get("latency_ms", last_latency_ms))

		if sustained and triggered:
			active_sustained_action = act
		elif act == "IDLE" or triggered:
			active_sustained_action = "IDLE"

		if triggered:
			action_received.emit(act, conf, sustained, data)

	if is_cv_connected and (now - last_packet_time) > TIMEOUT_SEC:
		is_cv_connected = false
		active_sustained_action = "IDLE"
		connection_changed.emit(false)


func _shutdown_cv_engine() -> void:
	send_control_command("QUIT")
	if _cv_pid > 0 and OS.is_process_running(_cv_pid):
		OS.delay_msec(120)
		if OS.is_process_running(_cv_pid):
			OS.kill(_cv_pid)
		_cv_pid = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_shutdown_cv_engine()


func _exit_tree() -> void:
	_shutdown_cv_engine()
	if is_listening:
		udp.close()
	if is_preview_listening:
		preview_udp.close()
	ctrl_udp.close()
