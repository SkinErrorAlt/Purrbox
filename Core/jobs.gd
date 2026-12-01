extends Node

enum Priority { LOOKING = 0, SOON = 1, WHENEVER = 2 }

class Job:
	var id: int
	var key: String
	var owner_id: int
	var priority: int
	var work: Callable
	var task_id: int = -1
	var cancelled := false
	var result: Variant = null
	var ran := false
	var waiters: Array[Callable] = []

var _next_id := 1
var _by_id: Dictionary = {}
var _by_key: Dictionary = {}
var _running: Array[Job] = []
var _pending: Array[Job] = []
var _max_running := 0


func _ready() -> void:
	_max_running = maxi(2, OS.get_processor_count() - 1)
	process_priority = -100


func submit(key: String, work: Callable, on_done: Callable = Callable(),
		priority: int = Priority.SOON, owner: Object = null) -> int:
	var existing: Job = _by_key.get(key)
	if existing != null and not existing.cancelled:
		if on_done.is_valid():
			existing.waiters.append(on_done)
		if priority < existing.priority:
			existing.priority = priority
			_sort_pending()
		return existing.id

	var j := Job.new()
	j.id = _next_id
	_next_id += 1
	j.key = key
	j.work = work
	j.priority = priority
	j.owner_id = owner.get_instance_id() if owner != null else 0
	if on_done.is_valid():
		j.waiters.append(on_done)

	_by_id[j.id] = j
	_by_key[key] = j
	_pending.append(j)
	_sort_pending()
	_pump()
	return j.id


func cancel(id: int) -> void:
	var j: Job = _by_id.get(id)
	if j == null:
		return
	_drop(j)


func cancel_key(key: String) -> void:
	var j: Job = _by_key.get(key)
	if j != null:
		_drop(j)


func cancel_owner(owner: Object) -> void:
	if owner == null:
		return
	var oid := owner.get_instance_id()
	for j: Job in _by_id.values().duplicate():
		if j.owner_id == oid:
			_drop(j)


func running_count() -> int:
	return _running.size()


func pending_count() -> int:
	return _pending.size()


func _drop(j: Job) -> void:
	j.cancelled = true
	j.waiters.clear()
	_pending.erase(j)
	_by_key.erase(j.key)
	if j.task_id == -1:
		_by_id.erase(j.id)
		_running.erase(j)


func _sort_pending() -> void:
	_pending.sort_custom(func(a: Job, b: Job) -> bool: return a.priority < b.priority)


func _pump() -> void:
	while _running.size() < _max_running and not _pending.is_empty():
		var j: Job = _pending.pop_front()
		if j.cancelled:
			continue
		j.task_id = WorkerThreadPool.add_task(_run.bind(j), false, j.key)
		_running.append(j)


func _run(j: Job) -> void:
	if j.cancelled:
		return
	j.result = j.work.call()
	j.ran = true


func _process(_delta: float) -> void:
	if _running.is_empty():
		if not _pending.is_empty():
			_pump()
		return

	var done: Array[Job] = []
	for j: Job in _running:
		if WorkerThreadPool.is_task_completed(j.task_id):
			done.append(j)

	for j: Job in done:
		WorkerThreadPool.wait_for_task_completion(j.task_id)
		_running.erase(j)
		_by_id.erase(j.id)
		if _by_key.get(j.key) == j:
			_by_key.erase(j.key)
		if j.cancelled or not j.ran:
			continue
		for w: Callable in j.waiters:
			if w.is_valid():
				w.call(j.result)
		Bus.job_finished.emit(j.id, j.result)

	_pump()


func _exit_tree() -> void:
	for j: Job in _running:
		if j.task_id != -1:
			WorkerThreadPool.wait_for_task_completion(j.task_id)
	_running.clear()
	_pending.clear()
	_by_id.clear()
	_by_key.clear()
