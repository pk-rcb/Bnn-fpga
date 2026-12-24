"""Export portable, individually named Verilog tops and packed ROMs.

Reuse the original benchmark generator; do not modify source parameters,
golden vectors or archived results. Python 3 standard library only.
"""
from pathlib import Path
from shutil import copyfile
from tempfile import TemporaryDirectory
import generate_cases as gen

ROOT = Path(__file__).resolve().parents[1]


def export_configurations():
    old_root = gen.ROOT
    count = rom_count = 0
    try:
        with TemporaryDirectory(prefix="bnn_configurations_") as temp:
            gen.ROOT = Path(temp)
            for dataset in gen.DATASETS:
                for arch in gen.ARCHS:
                    gen.make_case(ROOT / "parameters", dataset, arch, 8)
                    source = gen.ROOT / "generated" / dataset / arch
                    destination = ROOT / "parameters" / dataset / arch / "tiles"
                    destination.mkdir(parents=True, exist_ok=True)
                    wrapper_dir = ROOT / "configurations" / dataset
                    wrapper_dir.mkdir(parents=True, exist_ok=True)

                    arch_name = arch.replace("-", "_")
                    module = f"bnn_{dataset.lower()}_{arch_name}"
                    rom_dir = f"parameters/{dataset}/{arch}/tiles"
                    canonical = (source / "bnn_configured_top.v").read_text(encoding="utf-8")
                    wrapper = canonical.replace(
                        "module bnn_configured_top (",
                        f'module {module} #(\n    parameter ROM_DIR = "{rom_dir}"\n) (',
                        1,
                    )
                    assert wrapper != canonical
                    for rom in sorted(source.glob("*_tiles.mem")):
                        original = gen.literal(rom)
                        assert wrapper.count(original) == 1
                        wrapper = wrapper.replace(original, f'{{ROM_DIR, "/{rom.name}"}}')
                        copyfile(rom, destination / rom.name)
                        rom_count += 1

                    # Keep the logic and numeric configuration identical; only
                    # the top name and the initialization paths are changed.
                    assert gen.ROOT.as_posix() not in wrapper
                    wrapper = wrapper.replace(
                        "// Generated configuration:",
                        "// Run with HARDWARE as the tool working directory, or override ROM_DIR.\n"
                        "// Generated configuration:",
                        1,
                    )
                    (wrapper_dir / f"bnn_{arch_name}.v").write_text(
                        wrapper, encoding="utf-8"
                    )
                    count += 1
    finally:
        gen.ROOT = old_root
    assert count == 32 and rom_count == 160
    print(f"Exported {count} portable Verilog tops and {rom_count} packed ROM files.")


if __name__ == "__main__":
    export_configurations()
