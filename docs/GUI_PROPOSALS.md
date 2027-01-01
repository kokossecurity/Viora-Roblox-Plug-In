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

A successful response renders a temporary mockup inside Viora with a desktop
(16:9) or portrait (9:16) preview toggle and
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

- Only the exact top-level fields shown are accepted. Version 1 accepts only the base fields described here; version 2 extends them below.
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

## Version 2 responsive design and styling

Version 2 retains the version 1 node and geometry contract. Each node may
add a nonempty `style` object containing only the following optional fields.

| Field | Exact format | Native component |
| --- | --- | --- |
| corner | Integer 0–500, thousandths of the shorter side | UICorner |
| stroke | `{color, thickness, transparency}`: hex RGB, 1–8 pixels, 0–100 percent | UIStroke (border) |
| gradient | `{start, end, rotation}`: two hex RGB colors, integer angle -180–180° | UIGradient |
| padding | `{left, right, top, bottom}`: integers 0–200, thousandths of the parent dimension | UIPadding |
| layout | `{direction, gap, align}`: vertical/horizontal, integer 0–100 (thousandths), start/center/end | UIListLayout |

Only Frames may own a layout. Layout-managed direct children use x=y=0;
their order is the proposal's node order. The main-axis sum of sizes, gaps
and padding, and each cross-axis size plus padding, must fit in 1000 units.
For manually positioned children, the bounds plus padding must fit too.
Alignment is on the cross axis; alignment on the main axis starts at the
beginning. These are proportional layouts, not breakpoint-based layouts.

For example, the following style can be attached to a version 2 Frame:

```json
{
  "corner": 80,
  "stroke": {"color": "#AABBFF", "thickness": 2, "transparency": 25},
  "gradient": {"start": "#6B4AE3", "end": "#212038", "rotation": 45},
  "padding": {"left": 50, "right": 50, "top": 50, "bottom": 50},
  "layout": {"direction": "vertical", "gap": 25, "align": "center"}
}
```

Gradients tint the object's base color; use a white background for
the specified gradient colors without base-color tint. Pixel strokes and
text scaling can differ in the preview versus the actual viewport. Native
UI components are created with the same shared mapping in preview and
approved generation. All nested style data is copied and frozen before
review, and all components are included in the same history recording and
failure cleanup as their GUI objects. Legacy proposals remain valid;
unknown versions, unsupported component fields and overflowing stacks are
rejected rather than silently repaired.

Both language validators run against the same contract fixtures in CI.
The provider-to-companion exchange is tested with a simulated HTTP service.
Real Studio preview rendering, undo/redo behavior and live model quality require manual testing.
