# Privacy

SuperDictate recognizes speech locally on your Mac. It has no account system,
advertising, analytics, tracking, or automatic upload of diagnostic logs.

## Local data and retention

Microphone audio is processed on the Mac. While recording, SuperDictate also
writes a private recovery journal in its Application Support directory under
`SuperDictate/PendingDictations`. The journal is deleted after the recording
has been handled. If recording or recognition is interrupted, it can remain
until a later successful recovery; recovery puts the result in local history.
These files are not automatically uploaded.

After microphone permission is granted, startup briefly checks the audio input
and releases it. The app stops its capture engine while idle; it does not keep
an always-listening microphone session open between recordings.

Transcript history, usage totals, text corrections, and preferences are stored
in macOS preferences (UserDefaults, domain `com.local.superdictate`). They are
not stored in an online account. History keeps up to 100 recent entries. The
menu preview limit controls how many are shown in the menu, rather than the
archive's retention. You can delete entries or disable and clear history in
the app. Usage statistics are off by default and can be enabled in Settings.
Turning statistics off stops adding usage totals and hides the statistics
button; existing totals remain on the Mac. The statistics screen has a
separate reset action that clears totals without deleting transcript history.
Text corrections remain in local preferences.

With recognition during recording enabled, Parakeet temporarily caches audio
windows and intermediate results in memory for the current dictation. The
app releases this cache when processing ends. The recovery journal described
above works independently of this setting.

Parakeet TDT v3 weights are cached in FluidAudio's Application Support directory.
Additional models, including Parakeet Ultra, use `SuperDictate/LocalModels` in Application Support and
can be removed in Settings after switching to a different model. The Mac App
Store build stores its preferences and supporting files in its app sandbox
container. The direct download build uses the user's Library directories.

Audio files selected for transcription are read locally. Their text results
are saved to the output folder you choose. The app does not delete your source
audio or exported text files. If you choose a cloud-synced output or correction
file, the selected storage provider controls that file's synchronization.

Diagnostic logs in the applicable Library/Logs directory contain technical
events, durations, model information, and error details. They avoid dictated
text, but can include application names, device names, and selected file paths.
Logs stay local unless you explicitly export or share them. Review a diagnostic
file before sharing it. Optional correction sync only reads and writes the
file you choose.

## Network access and distribution channels

Both builds download model data over HTTPS from Hugging Face and its file
delivery services. These hosts receive normal connection information, such as
your IP address and the requested model files, under their own privacy terms.
Audio and transcripts are not included in model download requests. Once a
model is prepared, speech recognition works without an internet connection.

The Mac App Store build includes native speech engines. It downloads model
data rather than a Python runtime, has no cloud AI cleanup, and receives app
updates through Apple's App Store.

The direct download build can check the public GitHub releases endpoint for
updates and download a packaged speech runtime for optional models. Its
installer downloads the app from the same public repository.

## Optional AI cleanup in the direct download build

AI cleanup is off by default and is absent from the Mac App Store build. If
you explicitly enable it in the direct download build and supply an API key,
finished transcript text, together with the selected language and correction
instructions, is sent over HTTPS to your configured OpenAI-compatible
provider (default: Groq). Microphone audio is not sent. The provider's privacy
and retention terms apply; SuperDictate cannot control the provider's copies.

The API key is stored in macOS Keychain (service `com.local.superdictate.ai`).
It is not written to preferences, logs, or this repository. If cleanup fails,
the locally recognized text is used; the request is not queued for later.

## macOS permissions

- Microphone access captures speech during an active recording.
- Permission to post keyboard events inserts text into the focused app.
- Input Monitoring observes your configured global keyboard shortcuts.
- The direct download build also uses Accessibility APIs to locate and check
  the focused text field. The Mac App Store build does not read other apps'
  text fields through Accessibility APIs.
- In the Mac App Store build, selected external files and folders use saved
  security-scoped bookmarks. You may need to choose a file again if macOS
  can no longer restore its access.

You can change permissions in macOS System Settings. Launch at login is
optional and controlled through macOS Login Items.

## Contact

For privacy questions, use the project's support page:
https://github.com/shlgd/SuperDictate/issues. Do not include private recordings,
transcripts, API keys, or unreviewed diagnostic files in a public issue.
