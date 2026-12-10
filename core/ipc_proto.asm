// user/gfnt/core/ipc_proto.asm — Confined GFNT Worker IPC Wire Protocol (0 bytes emitted on import)
// Dual-Arch (`sysv_x64` + `aapcs64`), little-endian, compile-time layout proofs.
//
// Handle Slot Convention for confined worker invocation:
//   Slot 0..2: Standard self handles (SelfProc, SelfVmSpace, SelfJob)
//   Slot 3:    HANDLE_GFNT_CTL — OBJ_CHANNEL_END carrying GfntRequest / GfntReply + VmObj handles
//
// Security & Resource Contract:
//   - Callers should seal untrusted input VmObjs read-only (SYS_VMOBJ_SEAL_EXEC with
//     VMO_SEAL_FLAG_READ_ONLY) before transferring them, preventing concurrent mutation (TOCTOU)
//     while the worker parses font tables.
//   - For OP_CONVERT, the worker allocates up to 8 MiB scratch and up to 8 MiB working output
//     against its own Job quota (with quota-aware fallbacks to 4 MiB scratch / 2 MiB output)
//     and releases scratch before trimming the exact-sized sealed RO output VmObj.
//   - Produced out_vmo handles are permanently sealed VMO_F_SEALED_RO (NX) and granted with
//     RIGHT_READ | RIGHT_MAP | RIGHT_INSPECT | RIGHT_DUP | RIGHT_TRANSFER (no WRITE/EXEC/CONTROL).

import "l0/ipc_types.asm" as ipc

// ---- Capability Slot & Protocol Constants ----
HANDLE_GFNT_CTL     = (1 << 16) | 3         // Slot 3 (gen=1): worker control ChannelEnd
GFNT_MAGIC          = 0x544E4647            // "GFNT" little-endian (matches format.GFNT_MAGIC)

MAX_MERGE_INPUTS    = 4                     // Max GFNT packs merged per ChannelEnd message
MAX_INPUT_BYTES     = 16777216              // 16 MiB per attached input VmObj

// ---- Request Opcodes (GfntRequest.op) ----
OP_CONVERT          = 1                     // Convert attached RO in_vmo (TTF/OTF/WOFF1) -> sealed RO out_vmo (GFNT v2)
OP_VERIFY           = 2                     // Verify attached RO in_vmo (GFNT v2) -> face_count & crc32c
OP_MERGE            = 3                     // Merge attached RO in_vmo[0..handle_count-1] -> sealed RO out_vmo
OP_CONVERT_SYSTEM   = 4                     // Convert/verify handle 0 + synthesize 5-face system pack with default handle 1 -> sealed RO out_vmo

// ---- Frozen 48-Byte Request Payload (align 8) ----
struct GfntRequest, layout=c
    magic:      u32                         // +0x00  GFNT_MAGIC ("GFNT")
    op:         u16                         // +0x04  OP_CONVERT / OP_VERIFY / OP_MERGE / OP_CONVERT_SYSTEM
    role:       u8                          // +0x06  format.ROLE_* or 0xFF (auto-detect)
    slant:      u8                          // +0x07  format.SLANT_* or 0xFF (auto-detect)
    weight:     u16                         // +0x08  100..900 or 0 (auto-detect)
    repertoire: u16                         // +0x0A  0 = REP_ALL, 1 = REP_SYSTEM_UI
    flags:      u32                         // +0x0C  reserved (must be 0)
    in_len0:    u64                         // +0x10  byte length of input handle 0
    in_len1:    u64                         // +0x18  byte length of input handle 1 (OP_MERGE / OP_CONVERT_SYSTEM)
    in_len2:    u64                         // +0x20  byte length of input handle 2 (OP_MERGE)
    in_len3:    u64                         // +0x28  byte length of input handle 3 (OP_MERGE)
end

assert GfntRequest.SIZE == 48
assert GfntRequest.magic == 0
assert GfntRequest.op == 4
assert GfntRequest.role == 6
assert GfntRequest.slant == 7
assert GfntRequest.weight == 8
assert GfntRequest.repertoire == 10
assert GfntRequest.flags == 12
assert GfntRequest.in_len0 == 16
assert GfntRequest.in_len1 == 24
assert GfntRequest.in_len2 == 32
assert GfntRequest.in_len3 == 40
assert GfntRequest.SIZE <= ipc.CHAN_MAX_MSG_BYTES
assert MAX_MERGE_INPUTS <= ipc.CHAN_MAX_MSG_HANDLES

// ---- Frozen 32-Byte Reply Payload (align 8) ----
struct GfntReply, layout=c
    magic:      u32                         // +0x00  GFNT_MAGIC ("GFNT")
    status:     u32                         // +0x04  0 (format.OK) or format.ERR_*
    out_len:    u64                         // +0x08  byte length of produced GFNT in attached RO out_vmo (or 0)
    face_count: u32                         // +0x10  face count in verified/produced GFNT pack
    crc32c:     u32                         // +0x14  Castagnoli CRC32C of verified/produced GFNT pack
    reserved:   u64                         // +0x18  reserved (0)
end

assert GfntReply.SIZE == 32
assert GfntReply.magic == 0
assert GfntReply.status == 4
assert GfntReply.out_len == 8
assert GfntReply.face_count == 16
assert GfntReply.crc32c == 20
assert GfntReply.reserved == 24
assert GfntReply.SIZE <= ipc.CHAN_MAX_MSG_BYTES
