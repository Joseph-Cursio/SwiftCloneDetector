//
//  CloneFingerprint.swift
//  SwiftCloneDetectorKit
//
//  A stable, process-independent identity for a clone class, which a baseline
//  knows it by. It is made of the clone's code, apart from names and values,
//  its size and the file of each copy — not its line positions — so a clone
//  moving up or down within a file, or renamed, keeps the same identity, while
//  one with other code, or other copies, is surfaced as new.
//

/// A stable, process-independent identity for a clone class.
///
/// Built from the clone's mass, instance count, the code of each copy (see
/// ``CloneClass/codeHashes``), the file each copy is in and — for near-miss classes —
/// its similarity bucket. Deliberately *excludes* absolute line numbers so the
/// identity survives the clone drifting up or down its files as surrounding code
/// changes.
///
/// Two clones can have the same one: with `.type1`, code copied in two files, and
/// the same code by other names copied in those files too. So can two runs of
/// statements that share too few names to be one clone. ``Baseline`` counts them.
public func cloneFingerprint(for cloneClass: CloneClass) -> String {
    var hash = FNV64()
    hash.combine(UInt64(cloneClass.mass))
    hash.combine(UInt64(cloneClass.instances.count))
    if let similarity = cloneClass.similarity {
        // Bucket to whole percent so trivial float drift doesn't shift identity.
        let percentScale = 100.0
        hash.combine(UInt64(max(0, (similarity * percentScale).rounded())))
    }
    for codeHash in cloneClass.codeHashes {
        hash.combine(codeHash)
    }
    for path in cloneClass.instances.map(\.path).sorted() {
        hash.combine(path)
    }
    return hexString(hash.value)
}

/// Lower-case, zero-padded 16-digit hex for a `UInt64` — no Foundation needed.
private func hexString(_ value: UInt64) -> String {
    let digits = Array("0123456789abcdef")
    let bitsPerNibble = 4
    let nibbleMask: UInt64 = 0xf
    var result = ""
    var shift = UInt64.bitWidth - bitsPerNibble
    while shift >= 0 {
        let nibble = Int((value >> UInt64(shift)) & nibbleMask)
        result.append(digits[nibble])
        shift -= bitsPerNibble
    }
    return result
}
