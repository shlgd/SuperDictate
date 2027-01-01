# Attribution

SuperDictate is derived from
[Parakey](https://github.com/rcourtman/parakey), originally created by
Richard Courtman and distributed under the MIT License.

The original copyright notice and license are preserved in `LICENSE`.
SuperDictate includes substantial product, interface, service-management,
history, statistics, and dictation-workflow modifications by the SuperDictate
contributors.

The Parakeet speech model is loaded through
[FluidAudio](https://github.com/FluidInference/FluidAudio). Third-party Swift
package licenses remain available through their respective upstream projects.

The optional `SuperDictate-Model-v3.zip` release asset redistributes the
runtime Core ML subset of NVIDIA Parakeet TDT 0.6B v3 converted by
FluidInference. It is licensed under CC BY 4.0. Full attribution and the pinned
upstream revision are recorded in [MODEL_ATTRIBUTION.md](MODEL_ATTRIBUTION.md).

The optional TinyASR build uses the [TinyASR runtime and language pack](https://github.com/dkaraush/tinyasr/tree/c2e03f26442ab2e4b9e14c3919a85eede2f86d84)
(Apache-2.0) and [Silero VAD](https://github.com/snakers4/silero-vad) (MIT).
Their license texts ship in Contents/Resources/TinyASR.
