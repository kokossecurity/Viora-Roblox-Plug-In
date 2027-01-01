"""Cross-language contract and real loopback provider/bridge tests."""
import json
from pathlib import Path
import unittest
from unittest.mock import patch

from bridge.edits import parse_edit, valid_target, valid_edit
from bridge.proposals import ProposalError
from bridge.providers import Provider, ProviderRouter
from test_proposals import provider_reply
import test_providers

CASES = json.loads((Path(__file__).parent / "fixtures/edits.json").read_text())
TARGET = CASES[0]["target"]
EDIT = CASES[0]["edit"]


class EditContractTests(unittest.TestCase):
    def test_shared_contract(self):
        for case in CASES:
            with self.subTest(case=case["name"]):
                self.assertEqual(valid_target(case["target"]), case["targetValid"])
                self.assertEqual(valid_edit(case["edit"], case["target"]), case["valid"])
                if case["valid"]:
                    self.assertEqual(parse_edit(json.dumps(case["edit"]), case["target"]), case["edit"])
                else:
                    with self.assertRaises(ProposalError):
                        parse_edit(json.dumps(case["edit"]), case["target"])

    def test_reject_duplicate_and_unstructured(self):
        for raw in ('{"version":1,"summary":"x","changes":{"Visible":true,"Visible":false}}',
                    'not JSON', ' ` ` `json', '{"version":1,"summary":"x","changes":{"TextSize":NaN}}'):
            with self.assertRaises(ProposalError):
                parse_edit(raw, TARGET)

    def test_ui_local_approval_only(self):
        root = Path(__file__).resolve().parents[1]
        controller = (root / "src/Studio/BridgeController.luau").read_text()
        self.assertIn("view.Edit.Apply.Activated:Connect", controller)
        self.assertEqual(controller.count("pcall(EditApplicator.apply, plan, capture, true)"), 1)
        self.assertIn("selectionTicket ~= selectionRevision", controller)
        self.assertIn("payload.snapshot = captured.wire", controller)
        self.assertIn("Edit.validResponse(result, captured.wire)", controller)


class EditBridgeTests(unittest.TestCase):
    setUp = test_providers.ProviderBridgeTests.setUp
    close_server = test_providers.ProviderBridgeTests.close_server
    post = test_providers.ProviderBridgeTests.post
    connect = test_providers.ProviderBridgeTests.connect
    wait_result = test_providers.ProviderBridgeTests.wait_result

    def request_edit(self, session, **extra):
        payload = dict(session=session, prompt="restyle", mode="edit", consent=True, snapshot=TARGET)
        payload.update(extra)
        return self.post("/ai/start", payload)

    def test_provider_to_review(self):
        session = self.connect()
        self.model.server.response = provider_reply(json.dumps(EDIT))
        status, response = self.request_edit(session)
        self.assertEqual(status, 200)
        self.assertEqual(self.wait_result(session, response["id"]), {"status": "done", "edit": EDIT})
        body = self.model.server.requests[0][2]
        self.assertIn("selected Roblox GUI", body["messages"][0]["content"])
        self.assertEqual(json.loads(body["messages"][1]["content"])["gui_metadata"], TARGET)
        self.assertNotIn("tools", body)
        self.assertEqual(self.post("/ai/apply", {"session": session, "edit": EDIT})[0], 404)

    def test_missing_consent_or_incorrect_snapshot(self):
        session = self.connect()
        for fields in ({"consent": False}, {"snapshot": None}, {"snapshot": {"rows": [], "truncated": False}},
                       {"snapshot": dict(TARGET, targetId="abc")}, {"mode": "proposal"}):
            self.assertEqual(self.request_edit(session, **fields)[0], 400)
        self.assertEqual(self.model.server.requests, [])

    def test_invalid_result_never_crosses_boundary(self):
        session = self.connect()
        with patch.object(Provider, "edit", return_value={"version":1,"summary":"bad","changes":{"Source":"secret"}}):
            status, response = self.request_edit(session)
            self.assertEqual(status, 200)
            result = self.wait_result(session, response["id"])
            self.assertEqual(result["status"], "error")
            self.assertNotIn("edit", result)
            self.assertNotIn("secret", result["text"])

    def test_router_preserves_edit_contract(self):
        with test_providers.FakeModel() as second:
            self.state.provider = ProviderRouter((self.model.provider, second.provider))
            self.model.server.code = 503
            second.server.response = provider_reply(json.dumps(EDIT))
            _, data = self.post("/connect", {"protocol": 1})
            status, response = self.request_edit(data["session"], routeConsent=True)
            self.assertEqual(status, 200)
            self.assertEqual(self.wait_result(data["session"], response["id"]), {"status": "done", "edit": EDIT, "route": 2})
