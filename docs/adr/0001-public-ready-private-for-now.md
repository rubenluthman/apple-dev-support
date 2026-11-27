# Written public-ready, kept private for now
Status: Active · 2026-11-25

## Decision

The whole package (app helpers and test helpers) is written as if strangers will use it, and the repository stays private. Code, docs, tests and commit messages name no app, person or machine. Suite locations and environment flag names are parameters. The commit checks run in `going-public` mode, so the private-names and author-address checks apply to every commit. Making the repository public needs the owner's explicit yes.

## Why

Other Apple developers have the same problems: app code that repeats the same small pieces, and tests that write the real settings domain, close windows they did not make, or pass while checking nothing. Nothing public solves the settings and window parts. Writing for strangers now is cheap. Removing names, paths and hard-coded flags from a history of private commits later is not, and rewriting history breaks every pinned release.

## What we gave up

Some configuration parameters (suite location, flag name) that a private package would hard-code. No shortcuts that name our apps, even where one line would save a parameter.

## Revisit if

The owner decides to publish, or decides the package will never be public. In the second case the parameters may be simplified.
