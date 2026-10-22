## CdnDownloader — HTTP worker pool with per-file retry.
## Spawns N HTTPRequest children, queues file fetches, emits per-file results.
## Owner (CdnUpdater) listens to file_downloaded / file_failed to drive state.
class_name CdnDownloader
extends Node

# -- Signals --

## Emitted when a file completes (after retries).
signal file_downloaded(file_name: String, bytes: PackedByteArray)

## Emitted when a file exhausts retries. Caller should abort the batch.
signal file_failed(file_name: String, reason: String)

# -- Constants --

## Per-asset HTTPRequest timeout. 0.0 = disabled — per Godot docs, large file
## downloads should not use timeout (slow networks would fail mid-transfer
## otherwise). Retry/abort path still triggers on HTTP error or empty body.
const ASSET_TIMEOUT: float = 0.0
## Per-file retry attempts before giving up on the batch.
const RETRY_MAX: int = 3

# -- State --

## Number of parallel HTTP workers. Overridable for tests.
var _workers_count: int = OS.get_processor_count()
var _free_workers: Array[HTTPRequest] = []
var _pending_files: Array[String] = []
var _host: String = ""
var _inflight_count: int = 0
var _batch_completed: bool = false
## File metadata from remote project.manifest (`{file_name: {md5, size, ...}}`).
## Downloader only reads `md5` — passed by reference, no copy.
var _files_meta: Dictionary = { }

# -- Public API --


## Download a list of files from `host`. Awaits until all files complete OR
## first failure aborts the batch. Caller observes via signals.
## `files_meta`: optional remote project.manifest `files` dict — when present,
## each downloaded body's md5 is verified against `files_meta[name].md5`;
## mismatch consumes a retry slot just like an HTTP failure.
func download_files(
		host: String,
		files: Array[String],
		files_meta: Dictionary = { },
) -> void:
	_host = host
	_pending_files = files.duplicate()
	_files_meta = files_meta
	_inflight_count = 0
	_batch_completed = false
	_ensure_workers_spawned()
	if _pending_files.is_empty():
		return
	# Kick up to N parallel jobs.
	var initial: int = mini(_workers_count, _pending_files.size())
	for i: int in range(initial):
		_pump_next()
	# Wait until all in-flight settle.
	while _inflight_count > 0 or not _pending_files.is_empty():
		await get_tree().process_frame
		if _batch_completed:
			break

# -- Worker pool --


func _ensure_workers_spawned() -> void:
	while _free_workers.size() < _workers_count:
		var w := HTTPRequest.new()
		w.use_threads = true
		w.timeout = ASSET_TIMEOUT
		add_child(w)
		_free_workers.append(w)


func _pump_next() -> void:
	if _batch_completed:
		return
	if _pending_files.is_empty():
		return
	if _free_workers.is_empty():
		return
	# pop_back() is O(1); pop_front() would be O(n) and turn dequeuing 14k+
	# files (first install) into ~100M ops. Download order doesn't matter
	# because results are addressed by file_name in the file_downloaded signal.
	var file_name: String = _pending_files.pop_back()
	var worker: HTTPRequest = _free_workers.pop_back()
	_inflight_count += 1
	_fetch_with_retry(worker, file_name, RETRY_MAX)

# -- Per-file fetch with retry --


func _fetch_with_retry(worker: HTTPRequest, file_name: String, retries_left: int) -> void:
	var url: String = _host.path_join(file_name.uri_encode())
	var err: int = worker.request(url)
	if err != OK:
		_handle_retry_or_fail(worker, file_name, retries_left, "request_err:%d" % err)
		return
	var result: Array = await worker.request_completed
	# result = [result, response_code, headers, body]
	var http_result: int = int(result[0])
	var response_code: int = int(result[1])
	var body: PackedByteArray = result[3]
	if http_result != HTTPRequest.RESULT_SUCCESS or response_code != 200 or body.is_empty():
		_handle_retry_or_fail(
			worker,
			file_name,
			retries_left,
			"http_result=%d code=%d body_empty=%s" % [
				http_result,
				response_code,
				str(body.is_empty()),
			],
		)
		return
	# Content integrity check — guards against truncated body, cache poisoning,
	# CDN misconfig serving wrong content. Mismatch retries like an HTTP failure.
	var expected_md5: String = String(
		(_files_meta.get(file_name, { }) as Dictionary).get("md5", ""),
	)
	if not expected_md5.is_empty():
		var actual_md5: String = _compute_md5(body)
		if actual_md5 != expected_md5:
			_handle_retry_or_fail(
				worker,
				file_name,
				retries_left,
				"md5_mismatch expected=%s actual=%s size=%d" % [
					expected_md5,
					actual_md5,
					body.size(),
				],
			)
			return
	# Success.
	_free_workers.append(worker)
	_inflight_count -= 1
	file_downloaded.emit(file_name, body)
	_pump_next()


static var _md5_ctx: HashingContext = HashingContext.new()


static func _compute_md5(bytes: PackedByteArray) -> String:
	_md5_ctx.start(HashingContext.HASH_MD5)
	_md5_ctx.update(bytes)
	return _md5_ctx.finish().hex_encode()


func _handle_retry_or_fail(
		worker: HTTPRequest,
		file_name: String,
		retries_left: int,
		reason: String,
) -> void:
	if _batch_completed:
		_free_workers.append(worker)
		_inflight_count -= 1
		return
	if retries_left > 0:
		push_warning(
			"[CdnDownloader] %s failed (%s), retry %d" % [
				file_name,
				reason,
				retries_left - 1,
			],
		)
		_fetch_with_retry(worker, file_name, retries_left - 1)
		return
	# Exhausted.
	_free_workers.append(worker)
	_inflight_count -= 1
	_batch_completed = true
	file_failed.emit(file_name, "exhausted_retries:%s" % reason)


## Reset state for retry-after-fail. Owner calls before re-invoking download_files.
func reset() -> void:
	_pending_files.clear()
	_inflight_count = 0
	_batch_completed = false
