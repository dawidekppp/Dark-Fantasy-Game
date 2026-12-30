class_name JobQueue
extends RefCounted
## Small wrapper around WorkerThreadPool: bounded concurrency, results collected on the main thread.
## `work` runs on a worker and returns a value; `done` receives that value on the main thread.

## Set while a loading screen is up: frame time does not matter then, so queue and accept much more per frame.
static var hurry := false

var max_running := 3
var _waiting: Array[Dictionary] = []
var _running: Dictionary[int, Dictionary] = {}   # task id -> job


func _init(limit := 0) -> void:
	max_running = limit if limit > 0 else clampi(OS.get_processor_count() - 2, 2, 6)


## Lower `priority` runs first.
func add(priority: float, work: Callable, done: Callable) -> void:
	_waiting.append({p = priority, work = work, done = done, result = null})


func busy() -> int:
	return _waiting.size() + _running.size()


## Starts waiting jobs and hands over finished ones until `budget_usec` is used up.
func pump(budget_usec: int) -> void:
	var start := Time.get_ticks_usec()
	var limit := max_running * 4 if hurry else max_running
	if hurry:
		budget_usec = 40000
	for id: int in _running.keys():
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			var job := _running[id]
			_running.erase(id)
			job.done.call(job.result)
			if Time.get_ticks_usec() - start > budget_usec:
				break
	if _running.size() < limit and not _waiting.is_empty():
		_waiting.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.p < b.p)
		while _running.size() < limit and not _waiting.is_empty():
			var job: Dictionary = _waiting.pop_front()
			_running[WorkerThreadPool.add_task(func() -> void: job.result = job.work.call(), false, "world streaming")] = job


## Drops waiting jobs and blocks until running ones finish. Call before freeing anything a job uses.
func shutdown() -> void:
	_waiting.clear()
	for id: int in _running:
		WorkerThreadPool.wait_for_task_completion(id)
	_running.clear()
