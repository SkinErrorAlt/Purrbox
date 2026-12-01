extends "res://Tests/test_case.gd"


func test_runs_and_returns() -> void:
	var got := []
	Jobs.submit("t.basic", func() -> int: return 21 * 2,
		func(r: Variant) -> void: got.append(r))
	var done := await wait_until(func() -> bool: return got.size() > 0)
	ok(done, "job finished")
	if done:
		eq(got[0], 42, "result came back")


func test_result_is_on_main_thread() -> void:
	var ids := []
	var main := OS.get_thread_caller_id()
	Jobs.submit("t.thread", func() -> int: return 1,
		func(_r: Variant) -> void: ids.append(OS.get_thread_caller_id()))
	var done := await wait_until(func() -> bool: return ids.size() > 0)
	ok(done, "job finished")
	if done:
		eq(ids[0], main, "callback ran on the main thread")


func test_same_key_runs_once() -> void:
	var runs := [0]
	var answers := []
	var work := func() -> int:
		runs[0] += 1
		return 5
	Jobs.submit("t.dedup", work, func(r: Variant) -> void: answers.append(r))
	Jobs.submit("t.dedup", work, func(r: Variant) -> void: answers.append(r))
	Jobs.submit("t.dedup", work, func(r: Variant) -> void: answers.append(r))
	var done := await wait_until(func() -> bool: return answers.size() >= 3)
	ok(done, "all three callers answered")
	eq(runs[0], 1, "work ran once")
	if done:
		eq(answers[0], 5, "first answer right")
		eq(answers[2], 5, "third answer right")


func test_cancel_by_id() -> void:
	var got := []
	var id := Jobs.submit("t.cancel", func() -> int: return 1,
		func(_r: Variant) -> void: got.append(1))
	Jobs.cancel(id)
	await frames(30)
	eq(got.size(), 0, "cancelled job never answers")


func test_cancel_by_key() -> void:
	var got := []
	Jobs.submit("t.cancelkey", func() -> int: return 1,
		func(_r: Variant) -> void: got.append(1))
	Jobs.cancel_key("t.cancelkey")
	await frames(30)
	eq(got.size(), 0, "cancelled by key never answers")


func test_cancel_owner() -> void:
	var owner := Node.new()
	var got := []
	for i in 5:
		Jobs.submit("t.owner." + str(i), func() -> int: return i,
			func(_r: Variant) -> void: got.append(1), Jobs.Priority.SOON, owner)
	Jobs.cancel_owner(owner)
	await frames(30)
	eq(got.size(), 0, "everything the owner queued was cancelled")
	owner.free()


func test_cancel_unknown_is_safe() -> void:
	Jobs.cancel(999999)
	Jobs.cancel_key("t.nothing.here")
	Jobs.cancel_owner(null)
	ok(true, "cancelling nothing does not crash")


func test_many_all_finish() -> void:
	var got := []
	for i in 40:
		Jobs.submit("t.many." + str(i), func() -> int: return i,
			func(r: Variant) -> void: got.append(r))
	var done := await wait_until(func() -> bool: return got.size() >= 40, 600)
	ok(done, "all 40 finished")
	eq(got.size(), 40, "none lost")


func test_raising_priority_is_allowed() -> void:
	var got := []
	var id1 := Jobs.submit("t.prio", func() -> int: return 1,
		func(_r: Variant) -> void: got.append(1), Jobs.Priority.WHENEVER)
	var id2 := Jobs.submit("t.prio", func() -> int: return 1,
		func(_r: Variant) -> void: got.append(2), Jobs.Priority.LOOKING)
	eq(id1, id2, "same key returns the same job")
	var done := await wait_until(func() -> bool: return got.size() >= 2)
	ok(done, "both callers answered")


func test_error_in_work_does_not_hang() -> void:
	var got := []
	Jobs.submit("t.null", func() -> Variant: return null,
		func(r: Variant) -> void: got.append(r))
	var done := await wait_until(func() -> bool: return got.size() > 0)
	ok(done, "a job returning null still completes")
	if done:
		eq(got[0], null, "null came back as null")
