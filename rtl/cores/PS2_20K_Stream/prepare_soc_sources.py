#!/usr/bin/env python3
"""Genera una copia con namespace, sin editar el RTL original del ZIP.
Uso: python3 prepare_soc_sources.py salida.v
Evita colisiones comp/rsr con el multiplicador y otros nombres genericos.
"""
import re
import sys
from pathlib import Path
root = Path(__file__).resolve().parent
files = sorted((root / "TOP").rglob("*.v"))
names = set()
for path in files:
    names.update(re.findall(r"\bmodule\s+(\w+)", path.read_text()))
pattern = re.compile(r"\b(" + "|".join(sorted(names)) + r")\b")
output = Path(sys.argv[1])
output.parent.mkdir(parents=True, exist_ok=True)
with output.open("w") as stream:
    stream.write("// Generado: no editar. Fuentes originales conservadas en PS2_20K_Stream.\n")
    for path in files + [root / "peripheral_ps2_mouse.v"]:
        stream.write("\n// Fuente: " + str(path.relative_to(root)) + "\n")
        stream.write(pattern.sub(lambda m: "mouse_" + m.group(0), path.read_text()))
        stream.write("\n")
