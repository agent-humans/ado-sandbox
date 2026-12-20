# Keep Markdown out of Biome?

Decision [0030](../decisions/0030-lint-and-format-with-biome.md). Biome 2.6 can format Markdown, but it pads table separators (`| ---------- |`) against the update-docs `| --- |` rule, and it would rewrite append-only decision records. Markdown is excluded for now. Keep it excluded, or change the table rule and exclude only `docs/decisions/`?
