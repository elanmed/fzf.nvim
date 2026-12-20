# Repository instructions

See the Makefile for the available development, test, lint, format, documentation, and deploy targets. After making changes, run `make deploy` before considering the work complete.

## Agent skills

### Issue tracker

Local markdown: one directory per feature under `docs/<feature-slug>/` holding `spec.md` and `issues/NN-<slug>.md`. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default roles, each string equal to its role name. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `docs/GLOSSARY.md` and `docs/adr/`. See `docs/agents/domain.md`.
