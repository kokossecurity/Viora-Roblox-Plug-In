"""Cross-language contract fixtures and executable provider-to-preview protocol tests."""
import json
from pathlib import Path
import unittest
from unittest.mock import patch, MagicMock

from bridge.proposals import ProposalError, MAX_JSON_BYTES, parse_proposal, validate_proposal
from bridge.providers import Provider, ProviderError
from test_bridge import SNAPSHOT
import test_providers

ROOT = Path(__file__).resolve().parents[1]
CASES = json.loads((ROOT / "tests/fixtures/proposals.json").read_text(encoding="utf-8"))
VALID = CASES[0]["proposal"]


def provider_reply(proposal, **extra):
    return json.dumps({"choices": [{"message": {"content": proposal}, **extra}]}).encode()


class ProposalValidationTests(unittest.TestCase):
    def test_shared_contract(self):
        for case in CASES:
            with self.subTest(case=case["name"]):
                self.assertEqual(validate_proposal(case["proposal"]), case["valid"])
                if case["valid"]:
                    self.assertEqual(parse_proposal(json.dumps(case["proposal"])), case["proposal"])
                else:
                    with self.assertRaises(ProposalError):
                        parse_proposal(json.dumps(case["proposal"]))

    def test_v2_provider_round_trip_and_nested_credential_redaction(self):
        styled = next(case["proposal"] for case in CASES if case["name"] == "v2 styled vertical layout")
        with test_providers.FakeModel() as model:
            model.server.response = provider_reply(json.dumps(styled))
            self.assertEqual(model.provider.propose("responsive menu", None), styled)
            self.assertIn("version:2", model.server.requests[0][2]["messages"][0]["content"])
        # JSON-escaped nested values cannot slip through the credential check.
        provider = Provider("openai", "test-model", api_key="#AABBCC")
        raw = json.dumps(styled).replace("#AABBCC", chr(92) + "u0023AABBCC")
        response = MagicMock(status=200)
        response.getheader.return_value = "application/json"
        response.read.return_value = provider_reply(raw)
        with patch("bridge.providers.http.client.HTTPSConnection") as factory:
            factory.return_value.getresponse.return_value = response
            with self.assertRaises(ProviderError):
                provider.propose("menu", None)

    def test_preview_and_creation_share_style_mapping(self):
        view = (ROOT / "src/UI/ProposalView.luau").read_text()
        adapter = (ROOT / "src/Studio/ProposalApplicator.luau").read_text()
        self.assertIn("Style.apply(node, item, previewNew, StyleAdapter)", view)
        self.assertIn("Style.describe(node)", view)
        self.assertIn("Style.apply(node, item, new, StyleAdapter)", adapter)
        self.assertIn("9 / 16", view)
        self.assertIn("16 / 9", view)

    def test_strict_json_not_repaired(self):
        for raw in ("", "not json", "read this " + json.dumps(VALID),
                    "```json\n" + json.dumps(VALID) + "\n```",
                    '{"version":1,"version":1,"summary":"a","nodes":[]}',
                    '{"version":NaN,"summary":"a","nodes":[]}',
                    json.dumps(VALID) + " " * MAX_JSON_BYTES,
                    '{"version":1,"summary":"\\ud800","nodes":[]}'):
            with self.subTest(raw=raw[:60]), self.assertRaises(ProposalError):
                parse_proposal(raw)

    def test_valid_local_provider_structured_response(self):
        with test_providers.FakeModel() as model:
            model.server.response = provider_reply(json.dumps(VALID), finish_reason="stop")
            self.assertEqual(model.provider.propose("make a menu", SNAPSHOT), VALID)
            body = model.server.requests[0][2]
            self.assertIn("exactly one plain JSON object", body["messages"][0]["content"])
            self.assertEqual(body["max_tokens"], 4096)
            self.assertNotIn("tools", body)
            self.assertEqual(json.loads(body["messages"][1]["content"])["gui_metadata"], SNAPSHOT)

    def test_provider_rejects_truncated_proposal(self):
        with test_providers.FakeModel() as model:
            model.server.response = provider_reply(json.dumps(VALID), finish_reason="length")
            with self.assertRaises(ProviderError):
                model.provider.propose("make a menu", None)

    def test_provider_rejects_escaped_credential_in_proposal(self):
        provider = Provider("openai", "test-model", api_key="test-key")
        response = MagicMock(status=200)
        response.getheader.return_value = "application/json"
        raw = json.dumps(dict(VALID, summary="test-key")).replace("test-key", "test" + chr(92) + "u002dkey")
        response.read.return_value = provider_reply(raw)
        with patch("bridge.providers.http.client.HTTPSConnection") as factory:
            factory.return_value.getresponse.return_value = response
            with self.assertRaises(ProviderError):
                provider.propose("make a menu", None)

    def test_provider_rejects_plain_advice_in_proposal_mode(self):
        with test_providers.FakeModel() as model:
            with self.assertRaises(ProposalError):
                model.provider.propose("make a menu", None)

    def test_preview_is_isolated_and_inert(self):
        view = (ROOT / "src/UI/ProposalView.luau").read_text()
        controller = (ROOT / "src/Studio/BridgeController.luau").read_text()
        for forbidden in ("game:GetService", "GuiMutator", "ChangeHistoryService", "loadstring", "Instance.new(node.class)"):
            self.assertNotIn(forbidden, view)
        self.assertIn('previewNew("TextLabel")', view)
        self.assertEqual(view.count('Instance.new("TextButton")'), 3)  # aspect, discard and approve controls
        self.assertIn("Validator.validate(value)", view)
        self.assertIn("previewObjects[index]:Destroy()", view)
        self.assertIn("Proposal.validResponse(result)", controller)
        self.assertIn("view.Proposal.SetProposal(nil)", controller)
        self.assertNotIn("GuiMutator", controller)
        self.assertIn("view.Proposal.Apply.Activated:Connect", controller)
        self.assertIn("Generation.review(result.proposal, Proposal.validate)", controller)
        self.assertEqual(controller.count("pcall(Applicator.apply, approved, true)"), 1)
        self.assertIn("local approved = reviewed\n        reviewed = nil", controller)


class ProposalBridgeTests(unittest.TestCase):
    # Reuse the real fake-provider HTTP fixture without inheriting its test cases.
    setUp = test_providers.ProviderBridgeTests.setUp
    close_server = test_providers.ProviderBridgeTests.close_server
    post = test_providers.ProviderBridgeTests.post
    connect = test_providers.ProviderBridgeTests.connect
    wait_result = test_providers.ProviderBridgeTests.wait_result

    def request_proposal(self, session, **extra):
        return self.post("/ai/start", dict(session=session, prompt="Create a menu", consent=True, mode="proposal", **extra))

    def test_proposal_end_to_end_and_single_read(self):
        self.model.server.response = provider_reply(json.dumps(VALID))
        session = self.connect()
        status, data = self.request_proposal(session, snapshot=SNAPSHOT)
        self.assertEqual(status, 200)
        self.assertEqual(self.wait_result(session, data["id"]), {"status": "done", "proposal": VALID})
        self.assertEqual(self.post("/ai/status", {"session": session, "id": data["id"]})[0], 409)

    def test_invalid_provider_output_never_crosses_boundary(self):
        self.model.server.response = provider_reply('{"script":"private"}')
        session = self.connect()
        status, data = self.request_proposal(session)
        self.assertEqual(status, 200)
        answer = self.wait_result(session, data["id"])
        self.assertEqual(answer["status"], "error")
        self.assertNotIn("proposal", answer)
        self.assertNotIn("private", answer["text"])

    def test_revalidates_provider_object(self):
        session = self.connect()
        with patch.object(Provider, "propose", return_value={"script": "private"}):
            status, data = self.request_proposal(session)
            self.assertEqual(status, 200)
            self.assertEqual(self.wait_result(session, data["id"])["status"], "error")

    def test_unknown_mode_and_no_consent_rejected(self):
        session = self.connect()
        for mode in ("apply", {}, None):
            self.assertEqual(self.post("/ai/start", {"session": session, "prompt": "make", "consent": True, "mode": mode})[0], 400)
        self.assertEqual(self.post("/ai/start", {"session": session, "prompt": "make", "consent": False, "mode": "proposal"})[0], 400)
        self.assertEqual(self.model.server.requests, [])

    def test_proposal_prompt_only_and_no_apply_endpoint(self):
        self.model.server.response = provider_reply(json.dumps(VALID))
        session = self.connect()
        status, data = self.request_proposal(session)
        self.assertEqual(status, 200)
        self.wait_result(session, data["id"])
        body = self.model.server.requests[0][2]
        self.assertIsNone(json.loads(body["messages"][1]["content"])["gui_metadata"])
        self.assertEqual(self.post("/ai/apply", {"session": session, "proposal": VALID})[0], 404)

    def test_disconnected_session_cannot_retrieve_proposal(self):
        self.model.server.response = provider_reply(json.dumps(VALID))
        session = self.connect()
        status, data = self.request_proposal(session)
        self.assertEqual(status, 200)
        self.assertEqual(self.post("/disconnect", {"session": session})[0], 200)
        self.assertEqual(self.post("/ai/status", {"session": session, "id": data["id"]})[0], 409)


if __name__ == "__main__":
    unittest.main()
