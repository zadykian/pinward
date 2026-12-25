# CLAUDE.md

pinward is a pinentry for a Mac, which gpg's agent starts for one prompt. It releases an OpenPGP
card's stored PIN by Touch ID.

## Commands

```sh
make lint                  # every gate, as CI's lint job runs it; -k goes past a failure
make vale FILES=README.md  # one gate alone; the gates that check files take FILES
make test                  # the tests of what the system builds
swift test --filter NAME   # one test or suite
```

- On Linux the compiler and the tests cover the library alone. SwiftLint reads the program and its
  tests there too, but skips `statement_position`. CI's `lint` and `tests` jobs check the rest on a
  Mac.
- On a Mac the tests open the program's dialogs on the screen, for a second or two each.
- A green run on a Mac proves nothing for Linux: a Mac gives AppKit to the library too. CI's `linux`
  job fails on that.

## Where a new file goes

- A rule that a test can hold goes in the library, `Sources/PinwardCore`: the command line, the
  protocol, the match and the store. It imports Foundation alone, and takes the dialog and the
  seal as values, so that a test gives its own.
- What needs AppKit, LocalAuthentication, CryptoKit or Security goes in the program,
  `Sources/pinward`, thin over the library. `Package.swift` leaves it out on Linux, so no source
  file needs `#if os(macOS)`.
- A test that starts the built program goes in `Tests/pinwardTests`, which a Mac alone runs. One that
  waits in the application's loop goes in the suite `WaitTests` there, whose tests run one at a time.

## Hard rules

- `make lint` fails on any finding, warnings included. Fix it, or justify it in place with the
  linter's own mechanism and a reason, as `// swiftlint:disable:next NAME` with the reason beside
  it. Never add an exclusion, lower a severity or weaken a config in `.tools/lint/`.
- A download that a tool or a workflow uses is checked against a pinned SHA-256 before use
  ([.tools/run](../.tools/run)). An action is pinned by its full commit SHA, with its tag in a
  comment.
- No package dependency: a dependency would be one more download to pin.
- A PIN goes to no log, no error and no test's output.
- No test opens the Secure Enclave's key or the system's sheet: a runner has neither. A test that
  starts the program on a card's prompt gives it a home of its own, as `ProgramHome` does.
- The Mac's runner and the Xcode are pinned in [ci.yml](../.github/workflows/ci.yml). A bump
  changes them there and in the release workflow.
- `.github/pull_request_template.md` and `.github/ISSUE_TEMPLATE/` are the toolkit's, which its
  `tools/pin` writes. Never edit them here.
- Secrets are never in this repository. No word of the local list,
  `~/.config/ws/forbidden-words`, goes into it: not in its files, the names of files and branches,
  the commit messages, or the text of pull requests and issues. The hooks refuse a commit that
  holds one. Never print the list or a word of it, and never pass `--no-verify`.

## Commits

Commits follow the
[commits](https://github.com/zadykian/toolkit/blob/main/skills/commits/SKILL.md)
skill, and pull requests the
[pull-requests](https://github.com/zadykian/toolkit/blob/main/skills/pull-requests/SKILL.md)
skill. Commits are signed. Prose follows the
[writing](https://github.com/zadykian/toolkit/blob/main/skills/writing/SKILL.md) skill, which
`make vale` and `make rumdl` check.
