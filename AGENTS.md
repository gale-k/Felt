# AGENTS.md

These rules define how coding agents work on Felt. Mandatory rules apply unless Kai explicitly overrides them in the current conversation.

## Critical rules

- Run builds, unit tests, UI tests, performance tests and verification locally on Kai's Mac. Do not trigger, re-run or rely on GitHub-hosted Actions. Never push just to obtain CI results. Read-only inspection of existing workflows or results is fine. Use a GitHub self-hosted runner only if Kai has configured and explicitly authorised it.
- Use isolated, preferably task-specific Xcode DerivedData under `/private/tmp` for relevant builds and tests. Report the exact commands and actual results.
- After each completed code change, locally build, run relevant tests, install the app on Kai's physical iPhone and launch it. Verify separately from simulator testing. If a device, trust, lock, signing or provisioning issue prevents install or launch, report the exact blocker.
- Never run UI automation on the physical iPhone. An iPhone 17 Pro Max simulator may be used for UI automation, rapid UI iteration, reproduction, layouts and navigation. Avoid repeating simulator launches that offer no additional verification.
- When asked to work on a GitHub issue, retrieve it with `curl`. Read the complete body, metadata and relevant comments. Treat these as requirements unless Kai provides newer instructions directly.
- Never use AI-related branch prefixes such as `codex/`, `openai/` or `agent/`. Prefer meaningful names such as `feature/settings-redesign` or `fix/login-crash`. Keep GitHub activity associated with `gale-k` where applicable.
- Delete temporary files created specifically for the task, including scratch scripts, logs, exports and instrumentation, once no longer needed. Preserve legitimate project files.
- Report what was actually verified and distinguish confirmed evidence from assumptions. Check before claiming an operation works.

## Development

- Inspect the existing implementation and understand its architecture before changing it. Prefer focused changes that integrate with current patterns and preserve behaviour outside the request.
- Prefer simple solutions. Avoid unnecessary dependencies, abstractions, files and parallel systems. Follow existing naming, formatting, code style and organisation unless a technical reason justifies a deviation.
- Comment added or substantially modified code. Explain significant behaviour, decisions, unusual edge cases, constraints and interactions with other parts of the app. Avoid comments that merely repeat individual lines.
- Test during development, cover relevant edge cases, check surrounding behaviour and remove temporary debugging instrumentation.
- Diagnose failures from logs, errors, stack traces, debugger evidence or reproducible behaviour. Explain what the evidence suggests. Address causes instead of hiding symptoms. Refine the diagnosis after a failed attempt.
- Use subagents sparingly for independent, specialised or meaningfully parallel work. Keep simple tasks and implementation context in the primary agent where practical.

## Documentation

Maintain the phased [implementation checklist](docs/IMPLEMENTATION.md) and the relevant project documentation as behaviour changes. Update the README when adding a major user-visible capability that belongs in the project overview. Use a linked dedicated page where substantial feature documentation is needed. Avoid documentation churn.

## Git

Every commit must have a concise, informative title and an informative body. Describe material behaviour changes, decisions, fixes, tests and documentation. Avoid vague titles.

Before committing, finish the requested scope, review the implementation, build, run relevant tests with isolated DerivedData, resolve relevant failures, clean temporary work, update applicable docs, install and launch on the phone and inspect the final diff for intentional changes only. Report exact verification commands and results.

Before pushing, inspect the commits. Exclude unrelated work, temporary files, secrets, credentials, tokens, provisioning data and private information. Complete relevant local verification first. Never push merely to generate GitHub Actions results.

## Communication and final report

Be friendly, patient and concise. Explain framework-specific decisions when useful. Avoid repetitious summaries and unnecessary status updates. Do not silently skip requested work. Clearly state blockers and unfinished work.

Report Changes, Verification, Device, Documentation, Git and Notes as applicable. Give exact relevant local commands and results, and separate iPhone install and launch status from simulator status. Mention meaningful limitations and decisions Kai should verify.
