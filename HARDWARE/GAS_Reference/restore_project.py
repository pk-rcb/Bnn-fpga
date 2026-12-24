"""Reconstruct a minimal historical GAS Vivado project from the archived sources.

Python 3 standard library only. Does not run Vivado or restore old run outputs.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent
VERSIONS = ("V1_Combinational", "V2_Pipelined")


def restore(version, output=None):
    folder = ROOT / version
    manifest = json.loads((folder / "source_manifest.json").read_text(encoding="utf-8"))
    name = manifest["project_name"]
    dest = Path(output).resolve() if output else ROOT / "build" / version
    if dest.exists():
        raise FileExistsError(f"Refusing to overwrite existing project directory: {dest}")
    dest.mkdir(parents=True)
    srcdir = dest / f"{name}.srcs"

    for item in manifest["sources"]:
        source = folder / item["package_path"]
        assert hashlib.sha256(source.read_bytes()).hexdigest() == item["sha256"], source
        target = srcdir / item["original_srcs_path"]
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)

    # The original archive project references a text summary. The original
    # summary included machine-local paths, so use a local replacement note.
    (dest / "archive_project_summary.txt").write_text(
        "Reconstructed from the original GAS project source archive.\n"
        "See source_manifest.json in GAS_Reference for exact source hashes.\n"
        "Generated run products are intentionally omitted.\n", encoding="utf-8"
    )

    tree = ET.parse(folder / "project_template.xpr")
    tree.getroot().set("Path", (dest / f"{name}.xpr").as_posix())
    for option in tree.findall(".//Option"):
        if option.get("Name") == "CompiledLibDir":
            option.set("Val", (dest / f"{name}.cache" / "compile_simlib").as_posix())
    # Verify every project file reference before emitting the project.
    for node in tree.findall(".//File"):
        path = node.get("Path", "")
        if path.startswith("$PSRCDIR/"):
            referenced = srcdir / path.split("/", 1)[1]
        elif path.startswith("$PPRDIR/"):
            referenced = dest / path.split("/", 1)[1]
        else:
            raise ValueError(f"Unexpected project file reference: {path}")
        if not referenced.is_file():
            raise FileNotFoundError(referenced)
    # The XCI files are copied unmodified at their original paths; ensure
    # each relative COE reference still resolves correctly.
    for path in srcdir.rglob("*.xci"):
        xci = json.loads(path.read_text(encoding="utf-8"))["ip_inst"]
        coe = xci["parameters"]["component_parameters"]["Coe_File"][0]["value"]
        if not (path.parent / coe).resolve().is_file():
            raise FileNotFoundError(f"{path}: {coe}")
    project = dest / f"{name}.xpr"
    tree.write(project, encoding="UTF-8", xml_declaration=True)
    print(f"Restored source-only project: {project}")
    print("Open it in Vivado 2026.2; regenerate ROM IP output products and reset/re-run as needed.")
    return project


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version", choices=VERSIONS)
    parser.add_argument("--output", type=Path, help="New, empty destination folder")
    args = parser.parse_args()
    restore(args.version, args.output)
