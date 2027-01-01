# TinyASR trial on Apple Silicon

Parakeet TDT v3 stays the default. The optional build includes TinyASR and
Silero VAD in the signed app. Choose one language per recording from English,
Russian and Ukrainian. The same pack serves all three.

## Test without installing

Run from the repository root on macOS with Xcode and Rust (edition 2024).
The first build downloads the pinned runtime source and one language pack.
The test reads a local file and prints its transcript. It does not use the
microphone, clipboard, history or AI cleanup.

```bash
rtk bash scripts/test-tinyasr.sh
rtk bash scripts/test-tinyasr.sh "/path/to/recording.m4a" en
```

With no arguments the test synthesizes speech using the Samantha voice and
checks recognition, the final words and silence. For a recording, use
`en`, `ru` or `uk`. English is the default for the test script.

## Local build

Use a checkout matching the installed app and its signing identity.
Set `SUPERDICTATE_TINYASR=1` when running `scripts/install-local.sh`.
Keep the installer's identity check enabled. A publisher-signed release
requires the matching publisher identity.

For a locally signed installation, set `SUPERDICTATE_LOCAL_SIGNING_STORE`
to its existing signing directory. The installer verifies the certificate
against the installed bundle before building and checks the designated
requirement again before replacing the app.

In Settings → Dictation → Speech recognition model, choose TinyASR and its language, then Save. Switch back by
selecting Parakeet TDT v3 and saving again. For a fair comparison, keep
the input device and text cleanup settings the same for each model.
The file test measures raw recognition only.
