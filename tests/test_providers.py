"""Provider tests with a real loopback fake service; never call a paid API."""
import http.client
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
from pathlib import Path
import threading
import time
import unittest
from unittest.mock import patch, MagicMock

from bridge.providers import Provider, ProviderError, MAX_ANSWER, MAX_RESPONSE
from bridge.server import BridgeState, make_server, MCP
from test_bridge import TOKEN, SNAPSHOT, initialize


class ModelHandler(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def do_POST(self):
        data = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        self.server.requests.append((self.path, dict(self.headers), data))
        raw = self.server.response
        self.send_response(self.server.code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Location", "https://example.invalid/")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)


class FakeModel:
    def __enter__(self):
        self.server = HTTPServer(("127.0.0.1", 0), ModelHandler)
        self.server.requests = []
        self.server.code = 200
        self.server.response = b'{"choices":[{"message":{"content":"Use a UIListLayout."}}]}'
        self.thread = threading.Thread(target=self.server.serve_forever, kwargs={"poll_interval": .01}, daemon=True)
        self.thread.start()
        self.provider = Provider("local", "test-model", self.server.server_port)
        return self

    def __exit__(self, *_):
        self.server.shutdown()
        self.server.server_close()
        self.thread.join()


class ProviderConfigTests(unittest.TestCase):
    def test_disabled_default(self):
        self.assertIsNone(Provider.from_env({}))
        self.assertIsNone(Provider.from_env({"VIORA_AI_PROVIDER": "disabled", "VIORA_AI_API_KEY": "secret"}))

    def test_local_configuration_ignores_cloud_key(self):
        p = Provider.from_env({"VIORA_AI_PROVIDER": "local", "VIORA_AI_MODEL": "model:8b",
                               "VIORA_AI_LOCAL_PORT": "12345", "VIORA_AI_API_KEY": "secret"})
        self.assertEqual(p.port, 12345)
        self.assertNotIn("secret", repr(p))
        self.assertEqual(p.public_info(), {"kind": "local", "model": "model:8b"})
        self.assertEqual(p.api_key, "")

    def test_invalid_configuration(self):
        for env in (
            {"VIORA_AI_PROVIDER": "unknown", "VIORA_AI_MODEL": "model"},
            {"VIORA_AI_PROVIDER": "local", "VIORA_AI_MODEL": ""},
            {"VIORA_AI_PROVIDER": "local", "VIORA_AI_MODEL": "foo:cloud"},
            {"VIORA_AI_PROVIDER": "local", "VIORA_AI_MODEL": "foo", "VIORA_AI_LOCAL_PORT": "https://example.com"},
            {"VIORA_AI_PROVIDER": "local", "VIORA_AI_MODEL": "foo", "VIORA_AI_LOCAL_PORT": "47681"},
            {"VIORA_AI_PROVIDER": "openai", "VIORA_AI_MODEL": "foo"},
            {"VIORA_AI_PROVIDER": "openai", "VIORA_AI_MODEL": "foo", "VIORA_AI_API_KEY": "key\r\n"},
        ):
            with self.subTest(env=env), self.assertRaises(ValueError):
                Provider.from_env(env)

    def test_cloud_request_uses_fixed_tls_host_and_private_key(self):
        provider = Provider("openai", "test-model", api_key="test-key")
        response = MagicMock(status=200)
        response.getheader.return_value = "application/json"
        response.read.return_value = b'{"choices":[{"message":{"content":"Advice test-key"}}]}'
        with patch("bridge.providers.http.client.HTTPSConnection") as factory:
            connection = factory.return_value
            connection.getresponse.return_value = response
            self.assertEqual(provider.ask("question", None), "Advice [redacted]")
            self.assertEqual(factory.call_args.args, ("api.openai.com", 443))
            self.assertIsNotNone(factory.call_args.kwargs["context"])
            method, path, body, headers = connection.request.call_args.args
            self.assertEqual((method, path), ("POST", "/v1/chat/completions"))
            self.assertEqual(headers["Authorization"], "Bearer test-key")
            self.assertNotIn(b"test-key", body)
            self.assertFalse(json.loads(body)["store"])
            self.assertNotIn("test-key", repr(provider))
            self.assertNotIn("test-key", str(provider.public_info()))

    def test_local_real_http_exchanges_only_prompt_and_optional_metadata(self):
        with FakeModel() as model:
            self.assertEqual(model.provider.ask("question", SNAPSHOT), "Use a UIListLayout.")
            path, headers, body = model.server.requests[0]
            self.assertEqual(path, "/v1/chat/completions")
            self.assertNotIn("Authorization", headers)
            self.assertFalse(body["stream"])
            self.assertNotIn("tools", body)
            self.assertEqual(json.loads(body["messages"][1]["content"]),
                             {"question": "question", "gui_metadata": SNAPSHOT})
            model.provider.ask("other", None)
            self.assertIsNone(json.loads(model.server.requests[1][2]["messages"][1]["content"])["gui_metadata"])

    def test_redirect_not_followed(self):
        with FakeModel() as model:
            model.server.code = 302
            with self.assertRaises(ProviderError):
                model.provider.ask("question", None)
            self.assertEqual(len(model.server.requests), 1)

    def test_invalid_or_tool_response_rejected(self):
        with FakeModel() as model:
            for raw in (b'bad', b'{"choices":[]}', b'{"choices":[{"message":{"content":"x","tool_calls":[{}]}}]}'):
                model.server.response = raw
                with self.assertRaises(ProviderError):
                    model.provider.ask("question", None)

    def test_response_limit(self):
        with FakeModel() as model:
            model.server.response = json.dumps({"choices": [{"message": {"content": "x" * (MAX_ANSWER + 5)}}]}).encode()
            self.assertEqual(len(model.provider.ask("question", None)), MAX_ANSWER)
            model.server.response = b"x" * (MAX_RESPONSE + 1)
            with self.assertRaises(ProviderError):
                model.provider.ask("question", None)


class ProviderBridgeTests(unittest.TestCase):
    def setUp(self):
        self.model = FakeModel()
        self.model.__enter__()
        self.addCleanup(self.model.__exit__, None, None, None)
        self.state = BridgeState(TOKEN, provider=self.model.provider)
        self.server = make_server(self.state, 0)
        self.thread = threading.Thread(target=self.server.serve_forever, kwargs={"poll_interval": .01}, daemon=True)
        self.thread.start()
        self.addCleanup(self.close_server)

    def close_server(self):
        self.server.shutdown()
        self.server.server_close()
        self.thread.join()

    def post(self, path, payload, token=TOKEN):
        client = http.client.HTTPConnection("127.0.0.1", self.server.server_port, timeout=2)
        try:
            client.request("POST", path, json.dumps(payload), {"Content-Type": "application/json", "Authorization": "Bearer " + token})
            resp = client.getresponse()
            return resp.status, json.loads(resp.read())
        finally:
            client.close()

    def connect(self):
        status, response = self.post("/connect", {"protocol": 1})
        self.assertEqual(status, 200)
        self.assertEqual(response["provider"], {"kind": "local", "model": "test-model"})
        return response["session"]

    def wait_result(self, session, identifier):
        for _ in range(100):
            status, data = self.post("/ai/status", {"session": session, "id": identifier})
            self.assertEqual(status, 200)
            if data["status"] != "pending":
                return data
            time.sleep(.01)
        self.fail("Provider job did not finish")

    def test_disabled_provider_refuses_request(self):
        self.state.provider = None
        status, response = self.post("/connect", {"protocol": 1})
        self.assertEqual(status, 200)
        self.assertIsNone(response["provider"])
        self.assertEqual(self.post("/ai/start", {"session": response["session"], "prompt": "Advice?", "consent": True})[0], 409)
        self.assertEqual(self.model.server.requests, [])

    def test_expired_session_refuses_provider_call(self):
        session = self.connect()
        with self.state.condition:
            self.state.last_seen -= 20
        self.assertEqual(self.post("/ai/start", {"session": session, "prompt": "Advice?", "consent": True})[0], 409)
        self.assertEqual(self.model.server.requests, [])

    def test_connect_never_contacts_provider(self):
        self.connect()
        self.assertEqual(self.model.server.requests, [])

    def test_auth_consent_and_validation_required(self):
        session = self.connect()
        fields = {"session": session, "prompt": "Advice?", "consent": True}
        self.assertEqual(self.post("/ai/start", fields, token="wrong")[0], 401)
        self.assertEqual(self.post("/ai/start", dict(fields, session="wrong"))[0], 409)
        for changes in ({"consent": False}, {"consent": 1}, {"prompt": " "}, {"prompt": "a"*2001},
                        {"snapshot": {"rows": [], "truncated": False, "scripts": []}},
                        {"url": "https://example.com"}, {"api_key": "secret"}):
            self.assertEqual(self.post("/ai/start", dict(fields, **changes))[0], 400)
        self.assertEqual(self.model.server.requests, [])

    def test_end_to_end_and_single_use_answer(self):
        session = self.connect()
        status, data = self.post("/ai/start", {"session": session, "prompt": "Advice?", "consent": True, "snapshot": SNAPSHOT})
        self.assertEqual(status, 200)
        self.assertEqual(self.wait_result(session, data["id"]), {"status": "done", "text": "Use a UIListLayout."})
        self.assertEqual(self.post("/ai/status", {"session": session, "id": data["id"]})[0], 409)
        self.assertEqual(len(self.model.server.requests), 1)
        self.assertEqual(json.loads(self.model.server.requests[0][2]["messages"][1]["content"])["gui_metadata"], SNAPSHOT)

    def test_prompt_only_has_no_gui_metadata(self):
        session = self.connect()
        status, data = self.post("/ai/start", {"session": session, "prompt": "Advice?", "consent": True})
        self.assertEqual(status, 200)
        self.wait_result(session, data["id"])
        self.assertIsNone(json.loads(self.model.server.requests[0][2]["messages"][1]["content"])["gui_metadata"])

    def test_disconnect_revokes_answers(self):
        session = self.connect()
        status, data = self.post("/ai/start", {"session": session, "prompt": "Advice?", "consent": True})
        self.assertEqual(status, 200)
        self.assertEqual(self.post("/disconnect", {"session": session})[0], 200)
        self.assertEqual(self.post("/ai/status", {"session": session, "id": data["id"]})[0], 409)
        other = self.connect()
        self.assertEqual(self.post("/ai/status", {"session": other, "id": data["id"]})[0], 409)

    def test_one_in_flight_and_error_is_sanitized(self):
        session = self.connect()
        gate = threading.Event()
        entered = threading.Event()
        def fail(*_):
            entered.set()
            gate.wait(2)
            raise ProviderError("private secret")
        with patch.object(Provider, "ask", side_effect=fail):
            fields = {"session": session, "prompt": "Advice?", "consent": True}
            status, data = self.post("/ai/start", fields)
            self.assertEqual(status, 200)
            self.assertTrue(entered.wait(1))
            try:
                self.assertEqual(self.post("/ai/start", fields)[0], 409)
                self.assertEqual(self.post("/ai/status", {"session": session, "id": data["id"]})[1], {"status": "pending"})
            finally:
                gate.set()
            result = self.wait_result(session, data["id"])
            self.assertEqual(result["status"], "error")
            self.assertNotIn("secret", result["text"])

    def test_mcp_does_not_expose_provider_call(self):
        mcp = MCP(self.state)
        initialize(mcp)
        tools = mcp.handle({"jsonrpc": "2.0", "id": 2, "method": "tools/list"})["result"]["tools"]
        self.assertEqual({t["name"] for t in tools}, {"get_selection", "get_gui_hierarchy"})

    def test_prompt_composer_visible_without_provider(self):
        root = Path(__file__).resolve().parents[1]
        view = (root / "src/UI/BridgeView.luau").read_text()
        controller = (root / "src/Studio/BridgeController.luau").read_text()
        self.assertIn("ai.Visible = true", view)
        self.assertNotIn("ai.Visible = info ~= nil", view)
        self.assertIn("Protocol.promptControls(ready, busy)", view)
        self.assertIn("local mode = Protocol.DefaultAiMode", controller)
        self.assertIn("if not providerReady or asking", controller)
        self.assertNotIn('prompt.Text = ""', view.split("SetProvider = function(info)")[1])

    def test_studio_uses_explicit_two_button_consent_and_no_mutator(self):
        root = Path(__file__).resolve().parents[1]
        controller = (root / "src/Studio/BridgeController.luau").read_text()
        self.assertIn("view.Ask.Activated:Connect(function() ask(false)", controller)
        self.assertIn("view.AskWithHierarchy.Activated:Connect(function() ask(true)", controller)
        self.assertIn("consent = true", controller)
        self.assertIn("if shareHierarchy then", controller)
        self.assertNotIn("GuiMutator", controller)
        self.assertNotIn("loadstring", controller)


if __name__ == "__main__":
    unittest.main()
