# pinward

pinward is a pinentry for a Mac: the program that gpg's agent starts to ask for a PIN, a
passphrase or a confirmation. It shows each prompt in a dialog of its own. Touch ID will release
an OpenPGP card's stored PIN, so that a card session needs no typed one.

## Status

In development. Each PIN is typed yet: [the issues](https://github.com/zadykian/pinward/issues)
hold the plan for the stored one.

## Use

1. Install pinward ([Releases](#releases)), or build it.
2. Name its absolute path in `~/.gnupg/gpg-agent.conf`:

   ```text
   pinentry-program /path/to/pinward
   ```

3. Run `gpgconf --reload gpg-agent`. The next prompt opens in pinward's dialog.

## Limits

- A dialog that nobody answers closes after 60 seconds, or after the agent's `pinentry-timeout`.
  The first typed character stops that clock. A dialog left half typed stays open, and holds up
  each later login and signature by the card.
- pinward has no terminal mode: its dialog opens in the session of gpg's agent. Where the user's
  login at the Mac started the agent, a `gpg` in an ssh session opens the dialog on the Mac's
  screen.
- Under an agent that an ssh session started, each prompt fails, one asked at the Mac's screen too.
  gpg says "No pinentry", ssh says "agent refused operation", and the system's log has the reason:

  ```sh
  log show --last 5m --predicate 'subsystem == "pinward"'
  ```

  `gpgconf --kill gpg-agent` ends that agent. The next `gpg` run at the Mac's screen starts another.
- Nothing on the screen says that a security key waits for a touch: watch its light.
- pinward wipes its own copy of a PIN after the answer. The system's text field may leave one in
  the program's memory until the program ends, which is with the prompt.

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
