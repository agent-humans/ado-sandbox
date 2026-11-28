# Failures

The append-only log of **failed implementation attempts**: tries to meet a requirement that didn't work (decision 0021). It is not a log of every failed command.

1. **Automatic:** `scripts/hooks/failure-hook.sh` adds a line when a test run fails after an artifact the test covers has changed (a failed green attempt). Expected red runs aren't recorded.
2. **By hand:** when you abandon an approach, revert an attempt, or can't meet a requirement, run `bash scripts/hooks/failure-hook.sh note "<requirement or test>" "<what was tried and why it failed>"`.
3. When an entry teaches something, append an indented `- Lesson:` line under it. Never edit or delete lines, and never paste secrets.

Format: `- <UTC time> · implementation · <test> → <changed artifacts> · <first failing line>`, or `- <UTC time> · <requirement> · <what was tried>` for entries written by hand.

<!-- Append only. New lines go at the bottom; never edit or delete lines. -->

