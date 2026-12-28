# BlueBubbles

## bluebubbles-private-api-injection

BlueBubbles sends reactions and uses other features of its Private API by injecting a helper into Messages, which it starts itself for that. BlueBubbles asks for System Integrity Protection (SIP) to be turned off altogether, but macOS 27 needs only this:

- A system preference turns off library validation.
- SIP lets programs attach to any process (flag `0x4`). Otherwise `amfid` ignores that preference.
- SIP lets protected files be changed (flag `0x2`). Otherwise macOS kills one of its own applications when another program starts it directly.

No boot argument is needed.

- Context: 2026-12-28; BlueBubbles Server 1.9.12 on macOS 27.3.1
- Evidence: with library validation off, `0x2` alone ended in `Library Validation failed`, `0x4` alone in `Launch Constraint Violation`, and with `0x6` the helpers for Messages and for FaceTime both connected; on raiden-ei with `0x6` the helper connected to BlueBubbles, and the Apple Account stayed registered for iMessage; `amfid` checks for `0x4` before it reads the preference; <https://docs.bluebubbles.app/private-api/installation> on turning off all of SIP
- Probe: BlueBubbles shows under "Private API Status" whether the helper is connected
