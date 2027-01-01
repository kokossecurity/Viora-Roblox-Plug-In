"""Router coverage with real loopback services and no external API traffic."""
import json
import threading
import time
import unittest
from unittest.mock import patch

from bridge.proposals import ProposalError
from test_proposals import VALID, provider_reply
from bridge.providers import Provider, ProviderError, ProviderRouter, TemporaryProviderError, retry_delay
from test_providers import FakeModel
import test_providers


class RouterTests(unittest.TestCase):
    def test_config(self):
        routes = [{"kind": "local", "model": "qwen:8b", "port": 11434},
                  {"kind": "local", "model": "other", "port": 11435}]
        router = Provider.from_env({"VIORA_AI_PROVIDER": "router", "VIORA_AI_ROUTES": json.dumps(routes)})
        self.assertEqual(router.public_info(), {"kind": "router", "routes": routes})
        for invalid in [[], routes * 2, [routes[0], routes[0]],
                        [dict(routes[0], kind="openai")], [dict(routes[0], port=True)],
                        [dict(routes[0], port=47681)], [dict(routes[0], model="model:cloud")],
                        [dict(routes[0], url="https://invalid.example")]]:
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                ProviderRouter.from_config(json.dumps(invalid))

    def test_priority_and_shared_cooldown(self):
        with FakeModel() as first, FakeModel() as second:
            router = ProviderRouter((first.provider, Provider("local", "other", first.provider.port), second.provider))
            active = []
            allow = lambda index: active.append(index) or True
            router.run("question", None, "advice", allow)
            self.assertEqual(active, [1])
            first.server.code = 429
            active.clear()
            router.run("question", None, "advice", allow)
            self.assertEqual(active, [1, 3])
            self.assertEqual(len(first.server.requests), 2)
            active.clear()
            router.run("question", None, "advice", allow)
            self.assertEqual(active, [3])
            with patch("bridge.providers.time.monotonic", return_value=time.monotonic() + 61):
                first.server.code = 200
                active.clear()
                router.run("question", None, "advice", allow)
                self.assertEqual(active, [1])

    def test_temporary_only_and_no_unapproved_call(self):
        with FakeModel() as first, FakeModel() as second:
            for status in (401, 403, 404, 402, 302, 400):
                router = ProviderRouter((first.provider, second.provider))
                first.server.code = status
                with self.assertRaises(ProviderError):
                    router.run("question", None, "advice", lambda _: True)
                self.assertEqual(second.server.requests, [])
            first.server.code = 503
            router = ProviderRouter((first.provider, second.provider))
            with self.assertRaises(ProviderError):
                router.run("question", None, "advice", lambda index: index == 1)
            self.assertEqual(second.server.requests, [])
            router = ProviderRouter((first.provider, second.provider))
            self.assertEqual(router.run("question", None, "advice", lambda _: True), "Use a UIListLayout.")

    def test_all_unavailable_and_retry_delay(self):
        self.assertEqual(retry_delay("120", 60), 120)
        self.assertEqual(retry_delay("2", 60), 60)
        self.assertEqual(retry_delay("invalid", 60), 60)
        self.assertGreater(retry_delay("Wed, 01 Jan 2099 00:00:00 GMT", 60), 60)
        with FakeModel() as first:
            first.server.code = 429
            router = ProviderRouter((first.provider,))
            for _ in range(2):
                with self.assertRaises(ProviderError):
                    router.run("question", None, "advice", lambda _: True)
            self.assertEqual(len(first.server.requests), 1)

    def test_invalid_proposal_does_not_fallback(self):
        with FakeModel() as first, FakeModel() as second:
            router = ProviderRouter((first.provider, second.provider))
            with self.assertRaises(ProposalError):
                router.run("question", None, "proposal", lambda _: True)
            self.assertEqual(second.server.requests, [])


class RouterBridgeTests(unittest.TestCase):
    # Reuse the live bridge harness without inheriting its single-provider tests.
    setUp = test_providers.ProviderBridgeTests.setUp
    close_server = test_providers.ProviderBridgeTests.close_server
    post = test_providers.ProviderBridgeTests.post
    wait_result = test_providers.ProviderBridgeTests.wait_result

    def test_http_consent_and_reported_fallback(self):
        with FakeModel() as second:
            self.state.provider = ProviderRouter((self.model.provider, second.provider))
            self.model.server.code = 503
            status, data = self.post("/connect", {"protocol": 1})
            self.assertEqual(status, 200)
            self.assertEqual(data["provider"], self.state.provider.public_info())
            fields = {"session": data["session"], "prompt": "Advice?", "consent": True}
            self.assertEqual(self.post("/ai/start", fields)[0], 409)
            self.assertEqual(self.post("/ai/start", dict(fields, routeConsent=1))[0], 400)
            self.assertEqual(self.model.server.requests, [])
            status, result = self.post("/ai/start", dict(fields, routeConsent=True))
            self.assertEqual(status, 200)
            answer = self.wait_result(data["session"], result["id"])
            self.assertEqual(answer, {"status": "done", "text": "Use a UIListLayout.", "route": 2})
            self.assertEqual(len(second.server.requests), 1)

    def test_proposal_fallback_validates_preview(self):
        with FakeModel() as second:
            self.state.provider = ProviderRouter((self.model.provider, second.provider))
            self.model.server.code = 502
            second.server.response = provider_reply(json.dumps(VALID), finish_reason="stop")
            _, data = self.post("/connect", {"protocol": 1})
            fields = {"session": data["session"], "prompt": "Make a menu", "consent": True,
                      "routeConsent": True, "mode": "proposal"}
            status, result = self.post("/ai/start", fields)
            self.assertEqual(status, 200)
            self.assertEqual(self.wait_result(data["session"], result["id"]),
                             {"status": "done", "proposal": VALID, "route": 2})

    def test_disconnect_prevents_fallback(self):
        with FakeModel() as second:
            self.state.provider = ProviderRouter((self.model.provider, second.provider))
            _, data = self.post("/connect", {"protocol": 1})
            entered, gate = threading.Event(), threading.Event()

            def unavailable(*_):
                entered.set()
                gate.wait(2)
                raise TemporaryProviderError(15)

            with patch.object(Provider, "ask", side_effect=unavailable) as ask:
                _, result = self.post("/ai/start", {"session": data["session"], "prompt": "Advice?",
                                                   "consent": True, "routeConsent": True})
                try:
                    self.assertTrue(entered.wait(1))
                    self.assertEqual(self.post("/disconnect", {"session": data["session"]})[0], 200)
                finally:
                    gate.set()
                for _ in range(100):
                    if not self.state.ai_busy:
                        break
                    time.sleep(.01)
                self.assertFalse(self.state.ai_busy)
                self.assertEqual(ask.call_count, 1)
                self.assertEqual(second.server.requests, [])
