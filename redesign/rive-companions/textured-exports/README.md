# Original clay companions — actual Rive bitmap meshes

These four `.riv` exports embed the original soft 3D clay PNGs unchanged. This is the required appearance direction, replacing the earlier flat vector study. Each has 529 UV vertices, 968 triangles, five weighted bones and no scripts. The official Rive CLI 1.8.0 verifies and renders them locally without login or publishing.

Files: `luna-original.riv`, `miso-original.riv`, `maple-original.riv`, `pip-original.riv`.

The default state machine is `OriginalCompanionActions`. Numeric action states are 0 idle, 1 breathe, 2 listen, 3 small reach. These conservative authored motions preserve the original texture; mesh skinning/timeline animation is not a mass-spring physics solver. Browser spring physics and its complete helpful-action catalogue remain a separate implementation. Large limb rotations still need refined layers/topology; do not claim this is a complete production rig or verified Flutter integration.

See [manifest.json](manifest.json) for source/binary hashes, native rest comparisons and all four rendered states per pet. Maximum native rest-image channel differences are one or two RGB levels from mesh sampling. Build source/evidence: [textured-proof](../textured-proof/README.md), `../textured-proof/build_original_companions.py` and `../textured-proof/original-projects/`.
