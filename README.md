# pinward

pinward is a pinentry for a Mac: the program that gpg's agent starts to ask for a PIN, a
passphrase or a confirmation. It will show each prompt in a dialog of its own. Touch ID will
release an OpenPGP card's stored PIN, so that a card session needs no typed one.

## Status

In development. The program prints its version and does nothing else yet:
[the issues](https://github.com/zadykian/pinward/issues) hold the plan.

## Build and test

pinward is a Swift package with no dependency, in two parts:

- the library `PinwardCore`, on Foundation alone, builds and tests on Linux and on a Mac;
- the program `pinward` needs AppKit and the Secure Enclave, and builds on a Mac alone.

A Mac needs macOS 26 or later on arm64, and Xcode 26.6 or a Swift toolchain of its version. Linux
needs a Swift toolchain of 6.2 or later.

```sh
swift build          # on a Mac, builds .build/debug/pinward
swift test           # runs the tests of the parts that the system builds
```

## Checks

`make lint` runs every gate and fails on any finding, warnings included. `make test` runs the
tests, with warnings as errors.

```sh
make lint                   # every gate; -k goes past a failure
make vale FILES=README.md   # one gate alone; the gates that check files take FILES
make test                   # the tests
```

Both run on a Mac on arm64 and on Linux on x86_64. `.tools/run` downloads the gates' tools into
`.cache` and checks each against its SHA-256. The gates need curl, tar, unzip, git and jq, of which
Ubuntu may lack unzip and jq.

On Linux, SwiftLint reads every Swift file but skips its rule `statement_position`. The compiler
and the tests there leave out the program and its tests, which build on a Mac alone. CI covers the
rest: its jobs `lint` and `tests` run on a pinned macOS runner and Xcode, and `linux` runs
`make test` on Linux.

A pull request gets two more checks. The toolkit's `rules` comments on a commit, a size or a
description that breaks its rules. The `words` job checks the request for the words of a private
list.

## Hooks

The hooks in `.githooks` check each commit before git makes it. Enable them in a clone, and in its
worktrees, with the path of the checkout:

```sh
git config core.hooksPath "$PWD/.githooks"
```

Where `~/.config/ws/forbidden-words` exists, one word or phrase a line, they refuse a commit whose
added lines, file names or message hold one. They name the lines, never the word. Where gitleaks
is installed, they refuse a staged secret too.

## Releases

A tag `vX.Y.Z` on `main` publishes pinward for a Mac on Apple silicon. mise's `github:` backend
installs it, checked against GitHub's SHA-256 of the file and its attestation:

```sh
mise use -g github:zadykian/pinward
```

[release.md](.github/workflows/release.md) says how a release is cut.

## License

[MIT](LICENSE).
