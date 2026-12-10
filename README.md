# gfnt

**GFNT** — Clean, portable font container & freestanding dual-arch Kyogre/Hydro font conversion toolchain (`TTF` / `OTF` / `WOFF` → `.gfnt`).

Part of the **Groudon OS / Rayquaza Desktop** ecosystem (`https://github.com/groudon-os/groudon`).

## Philosophy

GFNT is for fonts what GVEC is for vector graphics:
- Native little-endian, 4/8-byte aligned structs with compile-time `assert` proofs.
- Zero OpenType/TrueType historical gremlins (no hinting bytecode VM, no big-endian table maze, no embedded display LUTs).
- Full Unicode (`U+0000..U+10FFFF`) via O(1) ASCII + sorted run table.
- Authoritative flat quadratic Bézier outlines at all sizes, with optional kerning and optional MTSDF acceleration.
- CRC32C-verified, strictly bounds-checked against untrusted font files.

## Mounting in Groudon

Mounted as a git submodule at `user/gfnt` inside `groudon-os/groudon`.

## License

MIT
