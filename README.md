# pinward

pinward is a pinentry for a Mac: the program that gpg's agent starts to ask for a PIN, a
passphrase or a confirmation. It shows each prompt in a dialog of its own, and keeps an OpenPGP
card's PIN where you ask for it. Touch ID then releases the PIN, so a card session needs no typed
one.

## Status

Early. CI alone has run pinward, on a Mac with no Secure Enclave, no Touch ID and no card: the
release of a stored PIN is untried. [The issues](https://github.com/zadykian/pinward/issues) hold
the trials to make by hand.

## Use

1. Install pinward ([Releases](#releases)), or build it.
2. Name its absolute path in `~/.gnupg/gpg-agent.conf`:

   ```text
   pinentry-program /path/to/pinward
   ```

3. Run `gpgconf --reload gpg-agent`. The next prompt opens in pinward's dialog.

### Keep a card's PIN

pinward knows a card's prompt by its English text, so scdaemon has to run in English.

1. Write a wrapper that starts scdaemon, whose path `gpgconf --list-components` gives, and make it
   executable:

   ```sh
   #!/bin/sh
   LC_ALL=C exec /path/to/scdaemon "$@"
   ```

2. Name the wrapper in `~/.gnupg/gpg-agent.conf`, and run `gpgconf --kill all`:

   ```text
   scdaemon-program /path/to/wrapper
   ```

3. At the card's next prompt, check "Keep this PIN on this Mac" and type the PIN.

The next prompt for that card is the system's sheet. It takes a finger, an Apple Watch or the Mac's
login password, and one cancel ends the request.

Run `pinward forget` before you change the card's PIN, by gpg on this Mac too, or where pinward says
that the stored PIN does not open or is too long. It deletes each stored PIN.

## Limits

- A dialog or a sheet that nobody answers closes after 60 seconds, or after the agent's
  `pinentry-timeout`. In a dialog, the first typed character stops that clock. A dialog left half
  typed stays open, and holds up each later login and signature by the card.
- pinward has no terminal mode: its dialog opens in the session of gpg's agent. Where the user's
  login at the Mac started the agent, a `gpg` in an ssh session opens the dialog on the Mac's
  screen.
- Under an agent that an ssh session started, each prompt fails, one asked at the Mac's screen too.
  gpg says "No pinentry", ssh says "agent refused operation", and the system's log has the reason.
  It tells too why a PIN could not be kept:

  ```sh
  log show --last 5m --predicate 'subsystem == "pinward"'
  ```

  `gpgconf --kill gpg-agent` ends that agent. The next `gpg` run at the Mac's screen starts another.
- The dialog takes 88 bytes for a card's PIN and 255 for a passphrase, by the buffers of gpg's agent.
  It refuses a longer entry and stays open. An accented letter has two bytes or more.
- For some prompts the agent takes a passphrase of up to 495 bytes, and pinward cannot tell them from
  the rest. So it refuses one of 256 or more there too, as for a file that `gpg -c` encrypted with
  such a passphrase. gpg decrypts that file with no dialog, by the passphrase in a file:

  ```sh
  gpg --batch --pinentry-mode loopback --passphrase-file FILE -d ENCRYPTED
  ```

- A program of yours may ask gpg's agent for a passphrase with no cache id, by a label that ends in
  no colon. pinward takes that prompt for a card's, with its 88 bytes.
- The card's user PIN alone is kept, sealed to a key of this Mac's Secure Enclave. The Admin PIN, the
  Reset Code, a YubiKey's PIV PINs and each passphrase are typed.
- A stale stored PIN costs one try and one failed request, on a card that allows 3 tries. The next
  prompt deletes it and asks you to type. A card that allows more tries tells of a refusal only
  below 3, so there a stale PIN spends all but two. On a card that allows fewer, you type each time.
- Any program of yours can send gpg's agent a prompt with the card's text, and gets the stored PIN
  after one Touch ID. The sheet names the card and the program that asked, which guards nothing. Give
  your finger only where you started a login or a signature.
- Where the prompt to unlock the card has no checkbox, no sheet and no error, scdaemon does not run
  in English: check its wrapper.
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
