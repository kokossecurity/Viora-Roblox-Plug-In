local Validator = require("../../src/Core/ProposalValidator")
local Protocol = require("../../src/Core/BridgeProtocol")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local cases = serde.decode("json", fs.readFile("tests/fixtures/proposals.json"))
for _, case in cases do
    assert(Validator.validate(case.proposal) == case.valid, case.name)
end
local valid = cases[1].proposal
assert(Validator.validResponse({status = "done", proposal = valid}))
assert(not Validator.validResponse({status = "done", proposal = valid, apply = true}))
assert(not Validator.validResponse({status = "error", proposal = valid}))
assert(not Validator.validResponse({status = "done", text = "advice"}))
assert(not Protocol.validAnswer({status = "done", proposal = valid}))
assert(not Protocol.validAnswer({status = "pending", proposal = valid}))
assert(Protocol.validAnswer({status = "done", text = "Advice"}))
print(string.format("%d proposal validation fixtures and 7 response assertions passed", #cases))
