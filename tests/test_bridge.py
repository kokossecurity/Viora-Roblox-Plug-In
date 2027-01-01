"""Executable HTTP/MCP integration and authorization tests."""
import http.client
import io
import json
from pathlib import Path
import threading
import time
import unittest

from bridge.server import BridgeError, BridgeState, MAX_BODY, MCP, TOOLS, make_server, serve_stdio, strict_json, valid_snapshot

TOKEN = "a" * 64
SNAPSHOT = {"rows": [{"name": "Menu", "class": "Frame", "depth": 1}], "truncated": False}


def initialize(mcp):
    result = mcp.handle({"jsonrpc": "2.0", "id": 1, "method": "initialize",
                         "params": {"protocolVersion": "2025-11-25", "capabilities": {},
                                    "clientInfo": {"name": "test", "version": "1"}}})
    assert result["result"]["protocolVersion"] == "2025-11-25"
    assert mcp.handle({"jsonrpc": "2.0", "method": "notifications/initialized"}) is None


class BridgeHTTPTests(unittest.TestCase):
    def setUp(self):
        self.state = BridgeState(TOKEN, timeout=0.4)
        self.server = make_server(self.state, 0)
        self.thread = threading.Thread(target=self.server.serve_forever, kwargs={"poll_interval": 0.01}, daemon=True)
        self.thread.start()

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        self.thread.join()

    def post(self, path, body=None, headers=None, raw=None):
        data = raw if raw is not None else json.dumps(body).encode()
        defaults = {"Authorization": "Bearer " + TOKEN, "Content-Type": "application/json"}
        defaults.update(headers or {})
        client = http.client.HTTPConnection("127.0.0.1", self.server.server_port, timeout=2)
        try:
            client.request("POST", path, data, defaults)
            reply = client.getresponse()
            return reply.status, json.loads(reply.read())
        finally:
            client.close()

    def connect(self):
        status, response = self.post("/connect", {"protocol": 1})
        self.assertEqual(status, 200)
        return response["session"]

    def test_only_loopback(self):
        self.assertEqual(self.server.server_address[0], "127.0.0.1")

    def test_wrong_token(self):
        self.assertEqual(self.post("/connect", {"protocol": 1}, {"Authorization": "Bearer wrong"})[0], 401)
        self.assertIsNone(self.state.session)

    def test_origin_and_host_rejected(self):
        self.assertEqual(self.post("/connect", {"protocol": 1}, {"Origin": "https://example.test"})[0], 403)
        self.assertEqual(self.post("/connect", {"protocol": 1}, {"Host": "example.test"})[0], 403)

    def test_unknown_route(self):
        self.assertEqual(self.post("/edit", {})[0], 404)

    def test_bad_json_and_duplicate_fields(self):
        self.assertEqual(self.post("/connect", raw=b"not json")[0], 400)
        self.assertEqual(self.post("/connect", raw=b'{"protocol":1,"protocol":1}')[0], 400)
        self.assertEqual(self.post("/connect", {"protocol": True})[0], 400)
        self.assertEqual(self.post("/connect", {"protocol": 1, "extra": 1})[0], 400)

    def test_body_limit(self):
        self.assertEqual(self.post("/connect", raw=b"x", headers={"Content-Length": str(MAX_BODY + 1)})[0], 413)

    def test_explicit_session_and_revocation(self):
        self.assertEqual(self.post("/poll", {"session": "bad"})[0], 409)
        session = self.connect()
        self.assertEqual(self.post("/connect", {"protocol": 1})[0], 409)
        self.assertEqual(self.post("/poll", {"session": session}), (200, {"job": None}))
        self.assertEqual(self.post("/disconnect", {"session": session})[0], 200)
        self.assertEqual(self.post("/poll", {"session": session})[0], 409)
        self.assertNotEqual(self.connect(), session)

    def test_unknown_result_rejected(self):
        session = self.connect()
        self.assertEqual(self.post("/result", {"session": session, "id": "0"*32, "result": SNAPSHOT})[0], 409)

    def test_end_to_end_mcp_to_studio(self):
        session = self.connect()
        mcp = MCP(self.state)
        initialize(mcp)
        responses = []
        worker = threading.Thread(target=lambda: responses.append(mcp.handle({
            "jsonrpc": "2.0", "id": 2, "method": "tools/call",
            "params": {"name": "get_gui_hierarchy", "arguments": {}}
        })))
        worker.start()
        job = None
        for _ in range(20):
            status, response = self.post("/poll", {"session": session})
            self.assertEqual(status, 200)
            job = response["job"]
            if job:
                break
            time.sleep(0.01)
        self.assertIsNotNone(job)
        self.assertEqual(job["tool"], "get_gui_hierarchy")
        bad = {"rows": [{"name": "Menu", "class": "Frame", "depth": 0, "source": "not allowed"}], "truncated": False}
        self.assertEqual(self.post("/result", {"session": session, "id": job["id"], "result": bad})[0], 409)
        self.assertEqual(self.post("/result", {"session": session, "id": job["id"], "result": SNAPSHOT})[0], 200)
        worker.join(timeout=2)
        self.assertFalse(worker.is_alive())
        self.assertFalse(responses[0]["result"]["isError"])
        self.assertEqual(json.loads(responses[0]["result"]["content"][0]["text"]), SNAPSHOT)


class BridgeProtocolTests(unittest.TestCase):
    def test_requires_strong_token(self):
        for token in ("", "abc", "A"*64, "z"*64):
            with self.assertRaises(ValueError):
                BridgeState(token)

    def test_expired_session(self):
        state = BridgeState(TOKEN, ttl=0)
        session = state.connect()
        with self.assertRaises(BridgeError):
            state.poll(session)

    def test_unconnected_tool_call(self):
        state = BridgeState(TOKEN)
        with self.assertRaisesRegex(BridgeError, "Connect"):
            state.call("get_selection")

    def test_timeout_removes_pending_job(self):
        state = BridgeState(TOKEN, timeout=0.01)
        session = state.connect()
        with self.assertRaisesRegex(BridgeError, "timed out"):
            state.call("get_selection")
        self.assertIsNone(state.poll(session))

    def test_disconnect_cancels_pending_job(self):
        state = BridgeState(TOKEN, timeout=1)
        session = state.connect()
        errors = []
        def call():
            try:
                state.call("get_selection")
            except BridgeError as exc:
                errors.append(str(exc))
        worker = threading.Thread(target=call)
        worker.start()
        for _ in range(50):
            if state.poll(session):
                break
            time.sleep(0.01)
        state.disconnect(session)
        worker.join(timeout=2)
        self.assertEqual(errors, ["Studio disconnected."])

    def test_snapshot_schema_is_bounded(self):
        self.assertTrue(valid_snapshot(SNAPSHOT))
        self.assertTrue(valid_snapshot({"rows": [], "truncated": False}))
        for invalid in (
            {"rows": SNAPSHOT["rows"] * 401, "truncated": False},
            {"rows": [{"name": "x"*101, "class": "Frame", "depth": 0}], "truncated": False},
            {"rows": [{"name": "x", "class": "Frame", "depth": True}], "truncated": False},
            {"rows": [{"name": "x", "class": "Frame", "depth": 33}], "truncated": False},
            {"rows": [], "truncated": "false"},
        ):
            self.assertFalse(valid_snapshot(invalid))

    def test_strict_json(self):
        for raw in (b'{"x": 1, "x": 2}', b'{"x": NaN}', b'\xff'):
            with self.assertRaises(ValueError):
                strict_json(raw)

    def test_mcp_requires_initialization_and_lists_only_read_tools(self):
        mcp = MCP(BridgeState(TOKEN))
        request = {"jsonrpc": "2.0", "id": 2, "method": "tools/list"}
        self.assertEqual(mcp.handle(request)["error"]["code"], -32002)
        initialize(mcp)
        tools = mcp.handle(request)["result"]["tools"]
        self.assertEqual({tool["name"] for tool in tools}, set(TOOLS))
        self.assertTrue(all(tool["annotations"]["readOnlyHint"] for tool in tools))

    def test_invalid_tool_and_arguments(self):
        mcp = MCP(BridgeState(TOKEN))
        initialize(mcp)
        for params in ({"name": "delete"}, {"name": "get_selection", "arguments": {"path": "Workspace"}},
                       {"name": ["get_selection"]}, {"name": "get_selection", "arguments": []}):
            response = mcp.handle({"jsonrpc": "2.0", "id": 3, "method": "tools/call", "params": params})
            self.assertEqual(response["error"]["code"], -32602)

    def test_stdio_newline_framing_and_notifications(self):
        mcp = MCP(BridgeState(TOKEN))
        messages = [
            {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
                "protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "test", "version": "1"}}},
            {"jsonrpc": "2.0", "method": "notifications/initialized"},
            {"jsonrpc": "2.0", "id": 2, "method": "tools/list"},
            {"jsonrpc": "2.0", "id": 3, "method": "tools/call", "params": {"name": "get_selection"}},
        ]
        data = b"".join(json.dumps(message).encode() + b"\n" for message in messages) + b"bad\n"
        output = io.StringIO()
        serve_stdio(mcp, io.BytesIO(data), output)
        responses = [json.loads(line) for line in output.getvalue().splitlines()]
        self.assertEqual([r["id"] for r in responses], [1, 2, 3, None])
        self.assertEqual(responses[0]["result"]["protocolVersion"], "2025-06-18")
        self.assertTrue(responses[2]["result"]["isError"])
        self.assertEqual(responses[3]["error"]["code"], -32700)

    def test_roblox_transport_is_fixed_and_read_only(self):
        root = Path(__file__).resolve().parents[1]
        controller = (root / "src/Studio/BridgeController.luau").read_text()
        self.assertIn('local BASE = "http://127.0.0.1:47681"', controller)
        self.assertIn("Protocol.validJob(job)", controller)
        self.assertIn("RunService:IsEdit()", controller)
        self.assertIn("view.Toggle.Activated:Connect", controller)
        self.assertIn('request("/disconnect"', controller)
        for forbidden in ("GuiMutator", "selection:Set", "Instance.new", ":Destroy()", "GetFullName"):
            self.assertNotIn(forbidden, controller)
