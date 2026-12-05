import asyncio
import hmac
import json
import sys
import time
from pathlib import Path

from starlette.concurrency import run_in_threadpool

from app import __version__, settings
from app.agent import config, consent, events
from app.engine import EngineError, EngineUnavailable, change_event, engine
from app.scripting import discovery, observe

HOST = "127.0.0.1"
LINE_LIMIT = 64 << 20
SKIP_LIMIT = 1 << 30
CHUNK = 1 << 20
TOO_LARGE = object()
CAPABILITIES = ["command", "batch", "catalogue", "guide", "events", "link"]
LINK_OPS = ("link.hello", "link.sync", "link.camera", "link.status")
LINK_READS = ("link.hello", "link.status")
GUIDE = "help.guide"
GROUP_MARKS = ("history.begin_group", "history.end_group")
ENVELOPE = ("id", "token", "op")
MAX_CONNECTIONS = 64
MAX_PENDING = 256
MAX_BATCH = 10000
EVENT_BACKLOG = 2000
POLL_SECONDS = 1.0
NAME_CHARS = 120
CLIENT_CHARS = 80
LABEL_CHARS = 200
DEFAULT_LABEL = "Script"
SCALARS = (str, int, float, bool, type(None))
OFF_WORDS = ("0", "false", "no", "off")
STATUS_CODES = {502: "engine_stopped", 503: "engine_unavailable", 504: "timeout"}
UNKNOWN = "unknown command "
LINK_COMMANDS = {op: op for op in LINK_OPS}


class Refusal(Exception):
    def __init__(self, code: str, message: str, **extra) -> None:
        super().__init__(message)
        self.code = code
        self.extra = extra

    def payload(self) -> dict:
        return {"code": self.code, "message": str(self), **self.extra}


def engine_refusal(error: Exception) -> Refusal:
    if isinstance(error, EngineUnavailable):
        return Refusal("engine_unavailable", str(error))
    code = getattr(error, "code", None)
    if not isinstance(code, str) or not code:
        code = "unknown_command" if str(error).startswith(UNKNOWN) else STATUS_CODES.get(getattr(error, "status", 422), "command_failed")
    return Refusal(code, str(error) or "The engine refused the command")


def result_refusal(result: dict) -> Refusal:
    failure = result.get("error")
    if isinstance(failure, dict):
        return Refusal(str(failure.get("code") or "refused"), str(failure.get("message") or "The engine refused the command"))
    return Refusal("refused", str(failure or result.get("reason") or "The engine refused the command"))


def encode(message: dict) -> bytes:
    return (json.dumps(message, separators=(",", ":"), ensure_ascii=False, default=str) + "\n").encode("utf-8")


def enabled() -> tuple[bool, str]:
    if config.env("SCRIPTING").lower() in OFF_WORDS:
        return False, "FORMSHOT_SCRIPTING=0 turns the scripting channel off"
    stored = settings.read()
    section = stored.get("scripting")
    flag = section.get("enabled") if isinstance(section, dict) else stored.get("scripting.enabled")
    if flag is False:
        return False, "The scripting channel is turned off in Preferences (scripting.enabled)"
    return True, ""


def text(value, limit: int, default: str = "") -> str:
    return value.strip()[:limit] if isinstance(value, str) and value.strip() else default


class Connection:
    def __init__(self, channel: "Channel", reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        self.channel = channel
        self.reader = reader
        self.writer = writer
        self.out: asyncio.Queue = asyncio.Queue()
        self.client = "script"
        self.capabilities: list[str] = []
        self.subscribed: set[str] = set()
        self.since = time.time()
        self.requests = 0
        self.tasks: set[asyncio.Task] = set()
        self.slots = asyncio.Semaphore(MAX_PENDING)
        self.buffer = bytearray()

    @property
    def source(self) -> str:
        return "plugin" if self.client.lower().startswith("plugin") or "plugin" in self.capabilities else "script"

    def describe(self) -> dict:
        return {"client": self.client, "source": self.source, "since": int(self.since), "requests": self.requests, "events": sorted(self.subscribed)}

    def send(self, message: dict) -> None:
        line = encode(message)
        if len(line) > LINE_LIMIT:
            line = encode({"id": message.get("id"), "error": {"code": "too_large", "message": "The reply is larger than 64 MiB; ask for less at once"}})
        self.out.put_nowait(line)

    def fail(self, rid, code: str, message: str) -> None:
        self.send({"id": rid, "error": {"code": code, "message": message}})

    def push_event(self, name: str, data: dict) -> None:
        if name in self.subscribed and self.out.qsize() < EVENT_BACKLOG:
            self.send({"event": name, "data": data})

    async def pump(self) -> None:
        while True:
            line = await self.out.get()
            if line is None:
                break
            try:
                self.writer.write(line)
                await self.writer.drain()
            except (ConnectionError, RuntimeError):
                break

    async def run(self) -> None:
        writer_task = asyncio.create_task(self.pump())
        try:
            await self.read_loop()
        finally:
            for task in list(self.tasks):
                task.cancel()
            self.out.put_nowait(None)
            try:
                await asyncio.wait_for(writer_task, 5.0)
            except (asyncio.TimeoutError, asyncio.CancelledError):
                writer_task.cancel()
            try:
                self.writer.close()
                await self.writer.wait_closed()
            except (ConnectionError, RuntimeError):
                pass

    async def read_loop(self) -> None:
        while True:
            raw = await self.next_line()
            if raw is None:
                return
            if raw is TOO_LARGE:
                self.fail(None, "too_large", "A request line is larger than 64 MiB; it was skipped")
                continue
            if not raw.strip():
                continue
            try:
                request = json.loads(raw)
            except (ValueError, UnicodeDecodeError):
                self.fail(None, "bad_json", "Each line is one JSON object with id, token and op")
                return
            if not isinstance(request, dict):
                self.fail(None, "bad_json", "Each line is one JSON object with id, token and op")
                return
            rid = request.get("id") if isinstance(request.get("id"), SCALARS) else None
            if not self.channel.token_ok(request.get("token")):
                self.fail(rid, "unauthorized", "The token is missing or wrong; read it from the discovery file")
                return
            if "id" not in request or not isinstance(request.get("id"), SCALARS):
                self.fail(None, "bad_request", "Every request carries an id (a JSON scalar)")
                continue
            self.requests += 1
            await self.slots.acquire()
            task = asyncio.create_task(self.answer(rid, request))
            self.tasks.add(task)
            task.add_done_callback(self.finished)

    async def next_line(self):
        skipping = False
        skipped = 0
        scanned = 0
        while True:
            end = self.buffer.find(b"\n", scanned)
            if end >= 0:
                line = bytes(self.buffer[:end])
                del self.buffer[:end + 1]
                return TOO_LARGE if skipping or len(line) > LINE_LIMIT else line
            if len(self.buffer) > LINE_LIMIT:
                skipping = True
                skipped += len(self.buffer)
                self.buffer.clear()
                if skipped > SKIP_LIMIT:
                    return None
            scanned = len(self.buffer)
            try:
                chunk = await self.reader.read(CHUNK)
            except ConnectionError:
                return None
            if not chunk:
                return None
            self.buffer += chunk

    def finished(self, task: asyncio.Task) -> None:
        self.tasks.discard(task)
        self.slots.release()

    async def answer(self, rid, request: dict) -> None:
        try:
            result = await self.channel.handle(self, request)
        except Refusal as refusal:
            self.send({"id": rid, "error": refusal.payload()})
        except asyncio.CancelledError:
            raise
        except Exception as error:
            self.send({"id": rid, "error": {"code": "internal", "message": f"The service failed on this request: {error}"}})
        else:
            self.send({"id": rid, "result": result})


async def lookup(name: str) -> tuple[bool | None, bool]:
    def look():
        return observe.known(name), observe.read_only(name)

    return await run_in_threadpool(look)


def run_batch(label: str, commands: list[tuple[str, dict]]):
    seen: list[tuple[str, dict, object, object]] = []
    results: list = []
    failure: tuple[int, Refusal] | None = None
    with engine.lock:
        transport = engine._connect()

        def call(name: str, args: dict):
            reply = transport.dispatch(name, args)
            seen.append((name, args, reply, getattr(transport, "meta", None)))
            return reply

        try:
            call("history.begin_group", {"label": label})
        except (EngineError, EngineUnavailable) as error:
            return results, (0, engine_refusal(error)), seen
        for index, (name, args) in enumerate(commands):
            try:
                reply = call(name, args)
            except (EngineError, EngineUnavailable) as error:
                failure = (index, engine_refusal(error))
                break
            if isinstance(reply, dict) and reply.get("ok") is False:
                failure = (index, result_refusal(reply))
                break
            results.append(reply)
        try:
            call("history.abandon_group" if failure else "history.end_group", {})
        except (EngineError, EngineUnavailable) as error:
            if failure is None:
                failure = (len(commands), engine_refusal(error))
    return results, failure, seen


class Channel:
    def __init__(self) -> None:
        self.server: asyncio.base_events.Server | None = None
        self.loop: asyncio.AbstractEventLoop | None = None
        self.token = discovery.new_token()
        self.port = 0
        self.file: Path | None = None
        self.connections: set[Connection] = set()
        self.reason = ""
        self.poller: asyncio.Task | None = None

    def token_ok(self, given) -> bool:
        return isinstance(given, str) and hmac.compare_digest(given.encode("utf-8"), self.token.encode("utf-8"))

    def describe(self) -> dict:
        return {"enabled": self.server is not None, "reason": self.reason, "port": self.port or None, "protocol": discovery.PROTOCOL,
                "discovery": str(self.file or discovery.path()), "headless": discovery.headless(),
                "clients": [c.describe() for c in self.connections]}

    async def start(self) -> None:
        on, why = enabled()
        if not on:
            self.reason = why
            return
        self.loop = asyncio.get_running_loop()
        try:
            self.server = await asyncio.start_server(self.accept, HOST, 0)
        except OSError as error:
            self.reason = f"The scripting channel could not listen on {HOST}: {error}"
            print(f"formshot: {self.reason}", file=sys.stderr)
            return
        self.port = self.server.sockets[0].getsockname()[1]
        try:
            self.file = await run_in_threadpool(discovery.write, self.port, self.token)
        except OSError as error:
            self.reason = f"The discovery file could not be written: {error}"
            print(f"formshot: {self.reason}", file=sys.stderr)
        observe.install()
        observe.listen(self.on_event)
        self.poller = asyncio.create_task(self.poll())
        self.loop.run_in_executor(None, observe.warm)

    async def stop(self) -> None:
        observe.unlisten(self.on_event)
        observe.uninstall()
        if self.poller is not None:
            self.poller.cancel()
        if self.server is not None:
            self.server.close()
            for connection in list(self.connections):
                connection.reader.feed_eof()
            try:
                await asyncio.wait_for(self.server.wait_closed(), 3.0)
            except asyncio.TimeoutError:
                pass
            self.server = None
        if self.file is not None:
            discovery.remove_own(self.file, self.token)
            self.file = None

    async def accept(self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        if len(self.connections) >= MAX_CONNECTIONS:
            writer.write(encode({"id": None, "error": {"code": "busy", "message": f"The channel holds {MAX_CONNECTIONS} connections already"}}))
            writer.close()
            return
        connection = Connection(self, reader, writer)
        self.connections.add(connection)
        try:
            await connection.run()
        finally:
            self.connections.discard(connection)

    def on_event(self, name: str, data: dict) -> None:
        loop = self.loop
        if loop is None or loop.is_closed():
            return
        loop.call_soon_threadsafe(self.fan_out, name, data)

    def fan_out(self, name: str, data: dict) -> None:
        for connection in list(self.connections):
            connection.push_event(name, data)

    def wants_polling(self) -> bool:
        return observe.listening() > 1 or any(c.subscribed.intersection(observe.POLLED) for c in self.connections)

    async def poll(self) -> None:
        while True:
            await asyncio.sleep(POLL_SECONDS)
            if self.wants_polling() and observe.pending():
                try:
                    await run_in_threadpool(observe.poll_once)
                except Exception:
                    continue

    def traffic(self, connection: Connection, source: str, name: str, ok: bool, started: float, label: str | None = None) -> None:
        payload = {"source": source, "client": connection.client, "name": name, "ok": ok, "ms": int((time.monotonic() - started) * 1000)}
        if label:
            payload["label"] = label
        events.publish("agent.traffic", **payload)

    async def handle(self, connection: Connection, request: dict):
        if consent.blocked():
            raise Refusal("blocked", consent.BLOCKED)
        op = request.get("op")
        if op == "hello":
            return self.hello(connection, request)
        if op == "catalogue":
            return await self.catalogue()
        if op == "command":
            return await self.command(connection, request)
        if op == "batch":
            return await self.batch(connection, request)
        if op == "guide":
            return await self.guide(request)
        if op == "events":
            return self.subscribe(connection, request)
        if op in LINK_OPS:
            return await self.link(connection, op, request)
        raise Refusal("unknown_op", f"op is one of hello, catalogue, command, batch, guide, events, {', '.join(LINK_OPS)}")

    def hello(self, connection: Connection, request: dict) -> dict:
        connection.client = text(request.get("client"), CLIENT_CHARS, connection.client)
        caps = request.get("capabilities")
        connection.capabilities = [str(c)[:40] for c in caps[:32]] if isinstance(caps, list) else []
        return {"protocol": discovery.PROTOCOL, "version": __version__, "headless": discovery.headless(), "capabilities": list(CAPABILITIES)}

    async def catalogue(self):
        try:
            return await run_in_threadpool(observe.catalogue)
        except (EngineUnavailable, EngineError) as error:
            raise engine_refusal(error) from None

    async def run_outside(self, name: str, args: dict, source: str):
        try:
            return await run_in_threadpool(engine.dispatch_outside, name, args, source)
        except (EngineUnavailable, EngineError) as error:
            raise engine_refusal(error) from None

    async def command(self, connection: Connection, request: dict):
        name = request.get("name")
        args = request.get("args", {})
        if not isinstance(name, str) or not name or len(name) > NAME_CHARS:
            raise Refusal("bad_request", "command needs name, a catalogue command")
        if args is None:
            args = {}
        if not isinstance(args, dict):
            raise Refusal("bad_request", "args must be a JSON object")
        listed, reads = await lookup(name)
        if listed is False:
            raise Refusal("unknown_command", f"unknown command \"{name}\"; the catalogue op lists every command")
        started = time.monotonic()
        try:
            result = await self.run_outside(name, args, connection.source)
        except Refusal:
            if not reads:
                self.traffic(connection, connection.source, name, False, started)
            raise
        if not reads:
            self.traffic(connection, connection.source, name, not (isinstance(result, dict) and result.get("ok") is False), started)
        return result

    async def batch(self, connection: Connection, request: dict) -> dict:
        label = text(request.get("label"), LABEL_CHARS, DEFAULT_LABEL)
        given = request.get("commands")
        if not isinstance(given, list) or not given:
            raise Refusal("bad_request", "batch needs commands, a list of {name, args}")
        if len(given) > MAX_BATCH:
            raise Refusal("bad_request", f"A batch holds at most {MAX_BATCH} commands")
        commands: list[tuple[str, dict]] = []
        for index, item in enumerate(given):
            name = item.get("name") if isinstance(item, dict) else None
            args = item.get("args", {}) if isinstance(item, dict) else None
            args = {} if args is None else args
            if not isinstance(name, str) or not name or len(name) > NAME_CHARS or not isinstance(args, dict):
                raise Refusal("bad_request", "Each batch entry is {name, args} with args a JSON object", index=index)
            commands.append((name, args))
        for index, (name, _args) in enumerate(commands):
            listed, _reads = await lookup(name)
            if listed is False:
                raise Refusal("unknown_command", f"unknown command \"{name}\"; nothing in the batch ran", index=index)
        started = time.monotonic()
        try:
            results, failure, seen = await run_in_threadpool(run_batch, label, commands)
        except (EngineUnavailable, EngineError) as error:
            raise engine_refusal(error) from None
        await run_in_threadpool(self.after_batch, seen, connection.source)
        self.traffic(connection, connection.source, "batch", failure is None, started, label)
        if failure is not None:
            index, refusal = failure
            refusal.extra["index"] = index
            refusal.args = (f"Batch entry {index} failed, and the batch was undone: {refusal}",)
            raise refusal
        return {"results": results}

    def after_batch(self, seen: list, source: str) -> None:
        kinds: dict[str, dict] = {}
        for name, args, reply, meta in seen:
            observe.observe(name, args, reply, meta, source)
            if name in GROUP_MARKS or observe.read_only(name):
                continue
            if isinstance(reply, dict) and reply.get("ok") is False:
                continue
            reply = reply if isinstance(reply, dict) else {}
            kinds[change_event(name)] = {"command": name, "change": reply.get("change"), "revision": reply.get("revision")}
        for kind, detail in kinds.items():
            events.publish(kind, source=source, **detail)

    async def guide(self, request: dict):
        page = request.get("page")
        if page is not None and not isinstance(page, str):
            raise Refusal("bad_request", "page is a guide page name")
        try:
            return await run_in_threadpool(engine.dispatch, GUIDE, {"page": page} if page else {})
        except (EngineUnavailable, EngineError) as error:
            raise engine_refusal(error) from None

    def subscribe(self, connection: Connection, request: dict) -> dict:
        names = request.get("subscribe")
        if not isinstance(names, list) or not all(isinstance(n, str) for n in names):
            raise Refusal("bad_request", f"subscribe is a list of event names: {', '.join(observe.NAMES)}")
        unknown = [n for n in names if n not in observe.NAMES]
        if unknown:
            raise Refusal("bad_request", f"Unknown event {unknown[0]}; the events are {', '.join(observe.NAMES)}")
        connection.subscribed = set(names)
        return {"ok": True}

    async def link(self, connection: Connection, op: str, request: dict):
        args = request.get("args")
        if args is None:
            args = {k: v for k, v in request.items() if k not in ENVELOPE}
        if not isinstance(args, dict):
            raise Refusal("bad_request", "args must be a JSON object")
        name = LINK_COMMANDS[op]
        if op in LINK_READS:
            try:
                return await run_in_threadpool(engine.dispatch, name, args)
            except (EngineUnavailable, EngineError) as error:
                raise engine_refusal(error) from None
        started = time.monotonic()
        label = text(args.get("label"), LABEL_CHARS) or None
        try:
            result = await self.run_outside(name, args, "link")
        except Refusal:
            self.traffic(connection, "link", op, False, started, label)
            raise
        self.traffic(connection, "link", op, not (isinstance(result, dict) and result.get("ok") is False), started, label)
        return result


channel = Channel()
