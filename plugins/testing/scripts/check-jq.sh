#!/usr/bin/env bash
# SessionStart: stay silent when jq is installed; otherwise tell Claude the coverage check is off.
if ! command -v jq >/dev/null 2>&1; then
  echo "Note from the testing plugin, relevant only if you write tests or coverage config: jq is not installed, so the coverage check after each write is skipped. Tell the user once, when you first write a test, to install it (https://jqlang.org/download)."
fi
exit 0
