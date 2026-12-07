#!/usr/bin/env python3
"""Lossless: switch already-compressed image entries that bsc deflated back to STORE.

roku-deploy (through v3.18.4) stores only .jpg/.jpeg/.png and deflates every other
extension, so .webp images reach tools/package/repack.py deflated and it refuses the
archive. Run this between bsc and repack. Only the compression method changes; payloads,
entry order and the DEFLATE level of non-image entries are preserved.
"""
import argparse
import os
from pathlib import Path
import tempfile
import zipfile


def store_images(path: Path) -> list[str]:
    changed: list[str] = []
    with zipfile.ZipFile(path) as source:
        entries = source.infolist()
        payloads = [(entry, source.read(entry)) for entry in entries]
    for entry, _ in payloads:
        if entry.filename.startswith("images/") and not entry.is_dir() and entry.compress_type != zipfile.ZIP_STORED:
            changed.append(entry.filename)
    if not changed:
        return changed
    fd, temporary = tempfile.mkstemp(prefix=f".{path.name}.", dir=path.parent)
    os.close(fd)
    temp = Path(temporary)
    try:
        with zipfile.ZipFile(temp, "w", compression=zipfile.ZIP_DEFLATED,
                             compresslevel=6, allowZip64=False) as target:
            for entry, data in payloads:
                info = zipfile.ZipInfo(entry.filename, date_time=(1980, 1, 1, 0, 0, 0))
                info.compress_type = zipfile.ZIP_STORED if entry.filename in changed else entry.compress_type
                info.create_system = 3
                info.external_attr = (0o40755 << 16 | 0x10) if entry.is_dir() else (0o100644 << 16)
                target.writestr(info, data, compresslevel=6)
        with zipfile.ZipFile(temp) as target:
            for entry, data in payloads:
                if target.read(entry.filename) != data:
                    raise ValueError(f"payload changed: {entry.filename}")
                if target.getinfo(entry.filename).compress_type != (zipfile.ZIP_STORED if entry.filename in changed else entry.compress_type):
                    raise ValueError(f"compression method changed: {entry.filename}")
        os.replace(temp, path)
    finally:
        temp.unlink(missing_ok=True)
    return changed


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    args = parser.parse_args()
    names = store_images(args.archive)
    print(f"stored {len(names)} image entr{'y' if len(names) == 1 else 'ies'} losslessly")
