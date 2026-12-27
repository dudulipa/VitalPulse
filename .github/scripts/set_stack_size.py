"""Grava o tamanho da pilha da thread principal (LC_MAIN) de um executável arm64.

O simulador dá 8 MB; o iPhone, 1 MB. Sem isto, um estouro de pilha só aparece no aparelho.
Uso: set_stack_size.py <executável> <bytes>   (depois, assinar de novo)
"""
import struct
import sys

LC_MAIN = 0x80000028


def patch(data: bytearray, size: int) -> None:
    magic, _, _, _, ncmds = struct.unpack_from("<5I", data, 0)
    if magic != 0xFEEDFACF:
        raise SystemExit("esperado um Mach-O de 64 bits com uma só arquitetura")
    offset = 32
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack_from("<2I", data, offset)
        if cmd == LC_MAIN:
            struct.pack_into("<Q", data, offset + 16, size)
            return
        offset += cmdsize
    raise SystemExit("LC_MAIN não encontrado")


if __name__ == "__main__":
    path, size = sys.argv[1], int(sys.argv[2], 0)
    with open(path, "rb") as file:
        data = bytearray(file.read())
    patch(data, size)
    with open(path, "wb") as file:
        file.write(data)
    print(f"{path}: pilha de {size} bytes")
