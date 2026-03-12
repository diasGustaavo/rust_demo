---
name: auto-commit
description: Generates a conventional commit message for the license auditor project, presents it for approval, then commits and pushes to origin.
allowed-tools: Bash, Read
---

# Auto Commit

Follow these steps precisely:

## 1. Gather context

Run these commands and analyze the output:
- `git status` to see all changed and untracked files.
- `git diff --cached` to see staged changes; also `git diff` for unstaged changes.
- `git log --oneline -5` to see recent commit message style (if any).

## 2. Generate the commit message

Write a **Conventional Commits** message with this structure:

```
<type>(<scope>): <short summary>

<body explaining the BUSINESS VALUE — why this matters for M&A due diligence>

- <bullet list of key technical changes>
```

Where:
- **type**: `feat`, `fix`, `chore`, `docs`, `refactor`, `test`, or `ci`
- **scope**: the area of the project (e.g., `api`, `audit`, `config`)
- **body**: explain the business value — why this license auditor helps technology due diligence during mergers and acquisitions.

## 3. Present and confirm

Show me the proposed commit message and the list of files that will be committed. Ask explicitly: **"Should I commit and push these changes?"**

Do NOT proceed until I confirm.

## 4. Commit and push

Only after I approve:
1. Stage all relevant files with `git add` (be specific — do not blindly `git add .`; exclude secrets or build artifacts).
2. Commit with the approved message.
3. Push to `origin` on the current branch.
4. Show the final `git log --oneline -3` to confirm success.
