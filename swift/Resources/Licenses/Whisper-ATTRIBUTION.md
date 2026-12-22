# Whisper models

SuperDictate's Mac App Store build offers optional on-device Whisper models
from OpenAI, converted to Core ML by Argmax. The inference engine, WhisperKit,
is distributed under the included MIT license. Its incorporated tokenizer
code and notices are included in WhisperKit-NOTICES.txt.

Model repository: https://huggingface.co/argmaxinc/whisperkit-coreml

Pinned model revision: 0f63a7800b00dd0226abd051b906c246e1907482

- Whisper Turbo: openai_whisper-large-v3-v20240930_turbo_632MB
- Whisper Large v3: openai_whisper-large-v3

Tokenizer repository: https://huggingface.co/openai/whisper-large-v3

Pinned tokenizer revision: 06f233fe06e710322aca913c1bc4249a0d71fce1

The original Whisper weights and tokenizer are provided under the MIT license;
the license is included in OpenAI-Whisper-LICENSE.txt. Model data is optional
and downloaded separately; no Python interpreter is downloaded in this build.
