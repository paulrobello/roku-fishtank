#!/usr/bin/env python3
"""CPU-only regression checks for restoring STORE on deflated image entries."""
from pathlib import Path
import tempfile
import unittest
import zipfile
from store_images import store_images


class StoreImagesTests(unittest.TestCase):
    def build(self, path: Path, data: dict[str, bytes]) -> None:
        with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            for name, content in data.items():
                method = zipfile.ZIP_STORED if name.endswith(".png") else zipfile.ZIP_DEFLATED
                archive.writestr(name, content, compress_type=method)

    def test_webp_becomes_stored_and_payloads_are_unchanged(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "channel.zip"
            data = {"manifest": b"title=Reef Tank\n" * 1000,
                    "source/main.brs": bytes(range(256)) * 30,
                    "images/fish/tang.webp": bytes(range(256)) * 10,
                    "images/fish/tang.png": bytes(range(128)) * 10,
                    "images/": b""}
            self.build(path, data)
            changed = store_images(path)
            self.assertEqual(changed, ["images/fish/tang.webp"])
            with zipfile.ZipFile(path) as archive:
                self.assertEqual(archive.namelist(), list(data))
                self.assertEqual(archive.getinfo("images/fish/tang.webp").compress_type, zipfile.ZIP_STORED)
                self.assertEqual(archive.getinfo("images/fish/tang.png").compress_type, zipfile.ZIP_STORED)
                self.assertEqual(archive.getinfo("manifest").compress_type, zipfile.ZIP_DEFLATED)
                self.assertIsNone(archive.testzip())
                for name, content in data.items():
                    self.assertEqual(archive.read(name), content)

    def test_already_stored_archive_is_not_rewritten(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "channel.zip"
            data = {"manifest": b"title=Reef Tank\n" * 100, "images/fish.png": b"image bytes"}
            with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED) as archive:
                archive.writestr("manifest", data["manifest"], compress_type=zipfile.ZIP_DEFLATED)
                archive.writestr("images/fish.png", data["images/fish.png"], compress_type=zipfile.ZIP_STORED)
            original = path.read_bytes()
            self.assertEqual(store_images(path), [])
            self.assertEqual(path.read_bytes(), original)


if __name__ == "__main__":
    unittest.main()
