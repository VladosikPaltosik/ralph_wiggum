# Ralph Wiggum

Long-running AI agent loop that iterates until tasks are done or max iterations hit.

## Contents

- **`ralph/ralph.sh`** — Main loop. Feeds `prd.json` + `progress.txt` into Claude (via `claude docker sandbox`), repeats until `<promise>COMPLETE</promise>` or limit.
- **`ralph/CLAUDE.md`** — Example agent instructions (read state → pick task → implement → update prd/progress).

## Usage

```bash
./ralph/ralph.sh [--sandbox <name>] [max_iterations]
```

Requires `prd.json` (task list with user stories) and `progress.txt` in the same dir. Uses `claude docker sandbox` for execution.
