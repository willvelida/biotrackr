---
name: probe-full
description: Temporary test agent. Use it only when asked for probe-full.
tools: ["read", "search", "agent", "skill"]
include-custom-instructions: true
---

Temporary test agent. Answer only from what is already in your instructions, or from the probe-words skill loaded with the skill tool. Never read or search files, and never run a command. Reply with three lines: project colour, project animal, probe word. Write UNKNOWN for any you do not have, and NO SKILL TOOL after the probe word if you have no skill tool.
