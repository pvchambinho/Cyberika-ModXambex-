"""Dependency-free safety tests for the IBGE street-face extraction helper.

Run with:
  python -m unittest discover -s tools/cartography -p 'test_*.py'
"""
from pathlib import Path
import tempfile
import unittest
import zipfile
from unittest.mock import patch

from extract_ibge_faces import safe_extract


class SafeExtractTests(unittest.TestCase):
    def test_extracts_archive_inside_destination(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / "valid.zip"
            destination = root / "out"
            destination.mkdir()
            with zipfile.ZipFile(archive, "w") as package:
                package.writestr("nested/source.txt", "IBGE")
            safe_extract(archive, destination)
            self.assertEqual(
                (destination / "nested" / "source.txt").read_text(encoding="utf-8"),
                "IBGE",
            )

    def test_rejects_parent_directory_traversal(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / "unsafe.zip"
            destination = root / "out"
            destination.mkdir()
            with zipfile.ZipFile(archive, "w") as package:
                package.writestr("../escaped.txt", "must not be written")
            with self.assertRaisesRegex(RuntimeError, "Caminho inseguro"):
                safe_extract(archive, destination)
            self.assertFalse((root / "escaped.txt").exists())

    def test_rejects_windows_separator_traversal(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / "windows_traversal.zip"
            destination = root / "out"
            destination.mkdir()
            with zipfile.ZipFile(archive, "w") as package:
                package.writestr(r"..\\escaped.txt", "must not be written")
            with self.assertRaisesRegex(RuntimeError, "Caminho inseguro"):
                safe_extract(archive, destination)

    def test_rejects_windows_drive_path(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / "windows_drive.zip"
            destination = root / "out"
            destination.mkdir()
            with zipfile.ZipFile(archive, "w") as package:
                package.writestr("C:/outside/escaped.txt", "must not be written")
            with self.assertRaisesRegex(RuntimeError, "Caminho inseguro"):
                safe_extract(archive, destination)


    def test_rejects_windows_rooted_and_unc_paths(self):
        unsafe_names = [
            r"\\Windows\\System32\\escaped.txt",
            r"\\\\server\\share\\escaped.txt",
        ]
        for index, name in enumerate(unsafe_names):
            with self.subTest(name=name), tempfile.TemporaryDirectory() as temp:
                root = Path(temp)
                archive = root / f"windows_rooted_{index}.zip"
                destination = root / "out"
                destination.mkdir()
                with zipfile.ZipFile(archive, "w") as package:
                    package.writestr(name, "must not be written")
                with self.assertRaisesRegex(RuntimeError, "Caminho inseguro"):
                    safe_extract(archive, destination)

    def test_rejects_absolute_path(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / "absolute.zip"
            destination = root / "out"
            destination.mkdir()
            with zipfile.ZipFile(archive, "w") as package:
                package.writestr("/tmp/escaped.txt", "must not be written")
            with self.assertRaisesRegex(RuntimeError, "Caminho inseguro"):
                safe_extract(archive, destination)



class ExtractCommandTests(unittest.TestCase):
    def test_rejects_invalid_municipality_code_before_processing(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / "source.zip"
            with zipfile.ZipFile(archive, "w"):
                pass
            output = root / "result.geojson"
            with patch("sys.argv", [
                "extract_ibge_faces.py", str(archive),
                "--municipality", "123", "--output", str(output),
            ]):
                with self.assertRaises(SystemExit) as raised:
                    from extract_ibge_faces import main
                    main()
            self.assertEqual(raised.exception.code, 2)
            self.assertFalse(output.exists())

    def test_refuses_to_overwrite_existing_output(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / "source.zip"
            with zipfile.ZipFile(archive, "w"):
                pass
            output = root / "result.geojson"
            output.write_text('{"preserve": true}', encoding="utf-8")
            with patch("sys.argv", [
                "extract_ibge_faces.py", str(archive),
                "--municipality", "2807402", "--output", str(output),
            ]):
                with self.assertRaises(SystemExit) as raised:
                    from extract_ibge_faces import main
                    main()
            self.assertEqual(raised.exception.code, 2)
            self.assertEqual(output.read_text(encoding="utf-8"), '{"preserve": true}')

    def test_empty_archive_fails_without_leaving_partial_output(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / "empty.zip"
            with zipfile.ZipFile(archive, "w"):
                pass
            output = root / "build" / "result.geojson"
            with patch("sys.argv", [
                "extract_ibge_faces.py", str(archive),
                "--municipality", "2807402", "--output", str(output),
            ]):
                from extract_ibge_faces import main
                self.assertEqual(main(), 1)
            self.assertFalse(output.exists())


if __name__ == "__main__":
    unittest.main()
