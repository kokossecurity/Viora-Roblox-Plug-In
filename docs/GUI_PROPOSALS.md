# Structured GUI proposals

Proposal mode asks the configured model to design a new interface, not to
edit an existing one. The local companion requests one JSON document and
validates it before returning it to Studio. The Studio core validates it
again. Neither model instructions nor the JSON are executable.

## Request and review

Authorize the optional AI connection, select **Mode: GUI proposal
(preview)**, and describe a design. The two preview buttons authorize a
consented request (including configured fallback routes in router mode), either prompt-only or prompt plus the bounded
StarterGui hierarchy. Existing instance references, arbitrary paths, code,
assets, remote resources, event handlers and mutation operations are not
supported.

A successful response renders a temporary 16:9 mockup inside Viora and
shows a property review. Text wraps and scales approximately to fit the
preview. Drawing order follows the node list and nested parent
relationships; buttons are inert labels. A preview is not a pixel-exact
representation of a game screen.

Discard it using **Discard proposal**. Switching mode, sending another
request, or disconnecting clears the current proposal. Review does not create, edit, or delete any authored instances, and does not
add a Studio history recording. Click **Approve and create new ScreenGui**
to publish the exact reviewed proposal to a uniquely named ScreenGui in
StarterGui. This is a local Studio action, never an MCP or HTTP endpoint.

Creation is limited to Edit mode and revalidates the frozen reviewed snapshot.
A detached hierarchy is assembled using fixed native GUI classes and
properties, then attached under StarterGui in one ChangeHistoryService
recording. Existing instances are not replaced or edited. Studio Undo / Redo
can reverse or restore the complete creation. Failed generation cancels the
recording and cleans up newly created objects; a cleanup or history failure
is reported. Approval is consumed when used, so another creation requires
a new review. TextButtons are native buttons without scripts or event handlers.

## Version 1 format

Example (a panel and a decorative button):

```json
{
  "version": 1,
  "summary": "Simple menu",
  "nodes": [
    {
      "parent": 0, "class": "Frame", "name": "Menu",
      "x": 0, "y": 0, "w": 1000, "h": 1000,
      "background": "#202030", "transparency": 0
    },
    {
      "parent": 1, "class": "TextButton", "name": "Play",
      "x": 250, "y": 400, "w": 500, "h": 200,
      "background": "#7650DD", "transparency": 0,
      "text": "Play", "textColor": "#FFFFFF", "textSize": 20
    }
  ]
}
```

- Only the exact top-level fields shown are accepted. Version must be 1.
- Summary is nonblank and limited to 240 UTF-8 bytes.
- Nodes are a dense ordered array of 1–20 elements. The root must be a
  Frame with parent 0 and full-canvas bounds. Every other node must reference
  an earlier Frame using a 1-based index. Maximum depth is four below root.
- Only Frame, TextLabel and TextButton are accepted. Every node has the
  same base fields. Text classes require all three text properties; frames
  may not contain them.
- Names have 1–48 ASCII letters, digits, spaces, underscores or hyphens
  and cannot be blank. Names need not be unique because parent references
  use indices, not names.
- Geometry is integer units out of 1,000 relative to the parent.
  Positions are nonnegative, sizes are positive and bounds must remain
  within the parent. Transparency is an integer percent from 0 to 100.
- Colors are hex RGB strings (#RRGGBB). Text is at most 200 UTF-8 bytes;
  textSize is an integer from 10 to 36. Control characters are not accepted.
- The companion rejects duplicate JSON keys, malformed or fenced JSON,
  invalid Unicode, additional fields, oversized documents and responses
  reported as incomplete. There is no schema repair or automatic retry.
  Providers may fail to follow the schema; choose a different compatible
  model or simplify the prompt if this occurs.

Both language validators run against the same contract fixtures in CI.
The provider-to-companion exchange is tested with a simulated HTTP service.
Real Studio preview rendering, undo/redo behavior and live model quality require manual testing.
