extends SceneTree

const Wire := preload("res://Core/Wire/wire.gd")
const Task := preload("res://Core/Wire/task.gd")

var wire: Wire
var task: Task
var hosting := false
var _last_print := 0
var _last_bytes := 0
var _seen := {}


func _init() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var box := _option(args, "--box", "main")
	var inbox := _option(args, "--inbox",
		OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).path_join("Purrbox").path_join(box))
	var dir := ProjectSettings.globalize_path("user://boxes").path_join(box).path_join("wire")
	var name := _option(args, "--name", "")
	var open_router := args.has("--open-router")
	args.erase("--open-router")
	var here_only := args.has("--here-only")
	args.erase("--here-only")
	DirAccess.make_dir_recursive_absolute(dir)
	if name.is_empty() and FileAccess.file_exists(dir.path_join("name.txt")):
		name = FileAccess.get_file_as_string(dir.path_join("name.txt")).strip_edges()
	elif not name.is_empty():
		var f := FileAccess.open(dir.path_join("name.txt"), FileAccess.WRITE)
		f.store_string(name)
		f.close()
	if name.is_empty():
		name = box.capitalize()

	if args.is_empty():
		_usage()
		quit(1)
		return

	wire = Wire.new()
	wire.auto_accept = inbox
	var why := wire.open(dir, name, inbox)
	if not why.is_empty():
		_end(why, 1)
		return

	var cmd: String = args.pop_front()
	match cmd:
		"host":
			_host(int(args[0]) if args.size() > 0 else Wire.DEFAULT_PORT, open_router, here_only)
		"join":
			if args.is_empty():
				_end("Paste the invite after join.", 1)
				return
			print("Joining...")
			task = wire.join(" ".join(args))
		"friends":
			var list := wire.peers()
			if list.is_empty():
				print("No friends yet. Run host and send them the invite, or join theirs.")
			for p: Dictionary in list:
				print("  %s   %s" % [p.name, "can be reached" if p.can_dial else "connects to you"])
			_end("", 0)
		"send":
			var who := _friend(args)
			if who.is_empty():
				return
			if args.size() < 2 or not FileAccess.file_exists(args[1]):
				_end("That file does not exist: " + (args[1] if args.size() > 1 else ""), 1)
				return
			print("Sending %s..." % args[1].get_file())
			task = wire.push(who, args[1])
		"share":
			if args.is_empty() or not FileAccess.file_exists(args[0]):
				_end("That file does not exist.", 1)
				return
			var to: Array = []
			if args.size() > 1:
				var who := wire.find_peer(args[1])
				if who.is_empty():
					_end("No friend called " + args[1], 1)
					return
				to = [who]
			wire.share(args[0], to)
			_end("Shared %s. Keep host running so it can be fetched." % args[0].get_file(), 0)
		"files":
			var who := _friend(args)
			if who.is_empty():
				return
			task = wire.list(who)
		"get":
			var who := _friend(args)
			if who.is_empty():
				return
			if args.size() < 2:
				_end("Say which file. Run files first to see the ids.", 1)
				return
			task = wire.pull(who, args[1])
		_:
			_usage()
			_end("", 1)


func _option(args: Array, flag: String, fallback: String) -> String:
	var i := args.find(flag)
	if i < 0 or i + 1 >= args.size():
		return fallback
	var v: String = args[i + 1]
	args.remove_at(i + 1)
	args.remove_at(i)
	return v


func _friend(args: Array) -> String:
	if args.is_empty():
		_end("Say which friend.", 1)
		return ""
	var who := wire.find_peer(args[0])
	if who.is_empty():
		_end("No friend called %s. Run friends to see who you are paired with." % args[0], 1)
	return who


func _host(port: int, open_router: bool, here_only: bool) -> void:
	var why := wire.host_on(port, "127.0.0.1" if here_only else "*")
	if not why.is_empty():
		_end(why, 1)
		return
	hosting = true
	print("Purrbox \"%s\" is open for friends on port %d." % [wire.name, wire.host.port])
	print("Received files go to " + wire.inbox)
	if open_router:
		print("Asking the router to let friends in...")
		task = wire.open_router(wire.host.port)
		return
	var local := wire.local_addresses()
	var where := "127.0.0.1" if here_only or local.is_empty() else local[0]
	if here_only:
		print("Only this computer can connect, so this is for trying it out.")
	else:
		print("This invite works on your own network. For a friend somewhere else, run host with")
		print("--open-router, which asks your router to forward port %d here, or forward it by hand." % wire.host.port)
	_print_invite(where)


func _process(_delta: float) -> bool:
	if wire == null:
		return false
	wire.poll()
	if hosting:
		_report_host()
	if task == null:
		return false
	if not task.finished():
		_report_progress()
		return false
	var done := task
	task = null
	if done.kind == "router":
		var where := ""
		if done.ok():
			where = str(done.result().outside)
			print("The router opened port %d." % wire.host.port)
		else:
			print(done.why())
			var local := wire.local_addresses()
			where = local[0] if not local.is_empty() else "127.0.0.1"
			print("This invite works on your own network only, unless port %d is forwarded to this computer." % wire.host.port)
		_print_invite(where)
		return false
	if not done.ok():
		_end(done.why(), 1)
		return true
	var r := done.result()
	match done.kind:
		"join":
			_end("Paired with %s. Send them files with: send \"%s\" <file>" % [r.name, r.name], 0)
		"list":
			var files: Array = r.get("files", [])
			if files.is_empty():
				print("They have not shared anything with you.")
			for f: Dictionary in files:
				print("  %s   %s   %s" % [f.sid, String.humanize_size(int(f.size)), f.name])
			_end("", 0)
		_:
			var resumed := " (picked up from %s)" % String.humanize_size(int(r.from)) if int(r.get("from", 0)) > 0 else ""
			_end("Done: %s%s" % [r.get("saved", ""), resumed], 0)
	return true


func _print_invite(where: String) -> void:
	print("")
	print("Send this invite to ONE friend. It works once and runs out in %d hours:" % Wire.INVITE_HOURS)
	print("")
	print("    " + wire.invite(where, wire.host.port))
	print("")
	print("Leave this window open. Close it to stop.")


func _report_progress() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_print < 1000:
		return
	var p := task.progress()
	if int(p.total) <= 0:
		return
	var rate := float(int(p.done) - _last_bytes) * 1000.0 / maxf(1.0, float(now - _last_print))
	_last_print = now
	_last_bytes = int(p.done)
	print("  %5.1f%%   %s of %s   %s/s" % [100.0 * int(p.done) / int(p.total),
		String.humanize_size(int(p.done)), String.humanize_size(int(p.total)), String.humanize_size(int(rate))])


func _report_host() -> void:
	if wire.host == null:
		return
	for t: Task in wire.host.activity():
		var key := t.get_instance_id()
		var state := t.state()
		if _seen.get(key, "") == state:
			continue
		_seen[key] = state
		var who: String = t.get_meta("peer", "")
		var file: String = t.get_meta("file", "")
		match state:
			"running":
				print("%s: %s %s" % [who, "sending you" if t.kind == "receiving" else "fetching", file])
			"done":
				print("%s: finished %s" % [who, file])
			"failed", "stopped":
				print("%s: %s stopped. %s" % [who, file, t.why()])


func _end(text: String, code: int) -> void:
	if not text.is_empty():
		print(text)
	if wire != null:
		wire.close()
	quit(code)


func _usage() -> void:
	print("""
Purrbox file sharing

  wire host                    open this Purrbox to friends and print an invite
  wire join <invite>           pair with a friend's Purrbox using their invite
  wire friends                 who you are paired with
  wire send <friend> <file>    send a file of any size. Run it again to resume
  wire share <file> [friend]   let a friend fetch a file from you
  wire files <friend>          what a friend has shared with you
  wire get <friend> <id>       fetch one of those files

  --open-router   with host: ask your router to let friends from outside in
  --here-only     with host: only this computer can connect, for trying it out
  --box <name>    which of your Purrboxes to use. Each has its own friends and keys
  --name <text>   what friends see this Purrbox called
  --inbox <dir>   where received files go
""")
