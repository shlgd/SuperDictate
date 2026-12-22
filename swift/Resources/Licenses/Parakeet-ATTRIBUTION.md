# Speech Model Attribution

The `SuperDictate-Model-v3.zip` release asset contains the Core ML files used
by SuperDictate for local speech recognition.

- Original model: [NVIDIA Parakeet TDT 0.6B v3](https://huggingface.co/nvidia/parakeet-tdt-0.6b-v3)
- Core ML conversion: [FluidInference/parakeet-tdt-0.6b-v3-coreml](https://huggingface.co/FluidInference/parakeet-tdt-0.6b-v3-coreml)
- Pinned upstream revision: `aed02740059203c4a87495924f685de3722ae9ce`
- License: [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/)

SuperDictate redistributes only the runtime Core ML subset required by the
application. The model files themselves are unmodified.

## Optional Parakeet Ultra

The app downloads the Core ML runtime files for
[Moondream Parakeet Ultra](https://huggingface.co/moondream/parakeet-ultra),
a post-trained version of NVIDIA Parakeet TDT 0.6B v3, on request.
[FluidInference's conversion](https://huggingface.co/FluidInference/parakeet-ultra-coreml/tree/95eaa59a39d4394f047a4dc5cce480388a60d1b6)
is used unmodified under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
The model weights are separate from the application and from the v3 archive.
