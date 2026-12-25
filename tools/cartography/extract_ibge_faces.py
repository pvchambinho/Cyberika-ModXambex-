#!/usr/bin/env python3
"""Extract IBGE 2022 street-face features for one municipality using GDAL/OGR.

Example:
  python tools/cartography/extract_ibge_faces.py SE_faces_de_logradouros_2022_shp.zip \
      --municipality 2807402 --output build/cartography/tobias_barreto_faces.geojson

The result is a street-face reference layer, never a neighborhood-boundary layer.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path, PureWindowsPath

MAX_ARCHIVE_MEMBERS = 100_000
MAX_UNCOMPRESSED_BYTES = 2 * 1024 * 1024 * 1024

REQUIRED_FIELDS = {
    "CD_SETOR", "CD_QUADRA", "CD_FACE", "NM_TIP_LOG",
    "NM_TIT_LOG", "NM_LOG", "TOT_RES", "TOT_GERAL",
}


def run(command: list[str]) -> str:
    try:
        result = subprocess.run(command, check=True, capture_output=True, text=True)
    except FileNotFoundError as exc:
        raise RuntimeError(f"Ferramenta GDAL ausente: {command[0]}") from exc
    except subprocess.CalledProcessError as exc:
        detail = (exc.stderr or exc.stdout).strip()
        raise RuntimeError(f"Falha em {' '.join(command[:2])}: {detail}") from exc
    return result.stdout + result.stderr


def safe_extract(archive: Path, destination: Path) -> None:
    root = destination.resolve()
    with zipfile.ZipFile(archive) as package:
        members = package.infolist()
        if len(members) > MAX_ARCHIVE_MEMBERS:
            raise RuntimeError(f"ZIP excede o limite de {MAX_ARCHIVE_MEMBERS} entradas.")
        total_size = sum(member.file_size for member in members)
        if total_size > MAX_UNCOMPRESSED_BYTES:
            raise RuntimeError(f"ZIP excede o limite descompactado de {MAX_UNCOMPRESSED_BYTES} bytes.")
        for member in members:
            # ZIP paths may be interpreted with Windows separators even when
            # extraction runs on POSIX; reject both forms before resolving.
            windows_path = PureWindowsPath(member.filename)
            normalized_parts = member.filename.replace("\\", "/").split("/")
            if windows_path.is_absolute() or windows_path.drive or ".." in normalized_parts:
                raise RuntimeError(f"Caminho inseguro no ZIP: {member.filename}")
            target = (destination / member.filename).resolve()
            if target != root and root not in target.parents:
                raise RuntimeError(f"Caminho inseguro no ZIP: {member.filename}")
        package.extractall(destination)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path, help="ZIP estadual oficial do IBGE")
    parser.add_argument("--municipality", default="2807402", help="Código IBGE de 7 dígitos")
    parser.add_argument("--output", required=True, type=Path, help="GeoJSON de saída")
    args = parser.parse_args()

    if not args.archive.is_file():
        parser.error(f"arquivo ZIP não encontrado: {args.archive}")
    if not args.municipality.isdigit() or len(args.municipality) != 7:
        parser.error("--municipality deve conter o código IBGE de 7 dígitos")

    if args.output.exists():
        parser.error(f"arquivo de saída já existe; escolha outro caminho: {args.output}")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="ibge_faces_") as temp:
        extracted = Path(temp)
        try:
            safe_extract(args.archive, extracted)
            shapefiles = sorted(extracted.rglob("*.shp"))
            if not shapefiles:
                raise RuntimeError("O ZIP não contém nenhum shapefile (.shp).")

            selected = None
            for candidate in shapefiles:
                metadata = run(["ogrinfo", "-ro", "-so", str(candidate)])
                if "CD_SETOR" in metadata:
                    selected = candidate
                    break
            if selected is None:
                raise RuntimeError("Nenhuma camada contém o campo CD_SETOR.")

            fields_report = run(["ogrinfo", "-ro", "-so", "-al", str(selected)])
            missing = sorted(field for field in REQUIRED_FIELDS if field not in fields_report)
            if missing:
                raise RuntimeError("Campos IBGE ausentes: " + ", ".join(missing))

            where = f"CD_SETOR LIKE '{args.municipality}%'"
            run([
                "ogr2ogr", "-f", "GeoJSON", str(args.output), str(selected),
                "-where", where, "-lco", "RFC7946=NO",
            ])

            result = json.loads(args.output.read_text(encoding="utf-8"))
            features = result.get("features", [])
            if not features:
                args.output.unlink(missing_ok=True)
                raise RuntimeError("Nenhuma face encontrada para o município informado.")
            invalid = [
                index for index, feature in enumerate(features)
                if not str(feature.get("properties", {}).get("CD_SETOR", "")).startswith(args.municipality)
                or not feature.get("geometry")
            ]
            if invalid:
                args.output.unlink(missing_ok=True)
                raise RuntimeError(f"Saída contém feições fora do município ou sem geometria: {invalid[:10]}")

            missing_names = sum(
                not str(feature.get("properties", {}).get("NM_LOG", "")).strip()
                for feature in features
            )
            print(json.dumps({
                "status": "ok",
                "municipality_code": args.municipality,
                "source_archive": args.archive.name,
                "source_layer": selected.name,
                "feature_count": len(features),
                "features_without_street_name": missing_names,
                "output": str(args.output),
                "crs_note": "Preservado conforme a fonte; verificar metadados do shapefile antes de uso métrico.",
                "usage": "Referência de faces/logradouros; não representa limites de bairros.",
            }, ensure_ascii=False, indent=2))
        except (zipfile.BadZipFile, OSError, RuntimeError, json.JSONDecodeError) as exc:
            # Never leave a partial GeoJSON that could be mistaken for a complete layer.
            args.output.unlink(missing_ok=True)
            print(f"ERRO: {exc}", file=sys.stderr)
            return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
