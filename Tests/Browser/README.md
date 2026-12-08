# Mobile workbench browser checks

These tests serve the actual `docs/index.html` on a temporary loopback port
and use touch input at a phone-sized viewport. They use synthetic vehicle
state and leave the workbench's runtime dependencies unchanged.

From `Tests/Browser` on a machine with Node.js 20 or newer:

```sh
npm ci
npx playwright install chromium
npm test
```

To run the same suite with Playwright WebKit, install it with
`npx playwright install webkit`, then run `VEYKRETH_BROWSER=webkit npm test`.
Playwright WebKit is useful browser coverage, not a substitute for a test on
physical iPhone Safari. On systems with a compatible Chromium already
installed, set `VEYKRETH_CHROMIUM_EXECUTABLE` to its executable path.

The checks cover real touch events, field-specific undo, downloaded audit
JSON, recovery across reloads, input validation, reset and a temporary
session when storage is blocked. Neither installation nor reading data
from another app is part of these tests.
