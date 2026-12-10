"""Imagen BRAM de 1024 palabras little endian, incluyendo relleno cero."""
import sys
from pathlib import Path
raw = Path(sys.argv[1]).read_bytes()
if len(raw) > 3840:
    raise SystemExit("Firmware invade la reserva minima de pila")
raw = raw.ljust(4096, b"\0")
Path(sys.argv[2]).write_text("".join(f"{int.from_bytes(raw[i:i+4], 'little'):08x}\n" for i in range(0,4096,4)))
