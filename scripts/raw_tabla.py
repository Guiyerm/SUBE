"""Materializa 1RAW (todos TEXT) desde una versión verificada de PRELANDING."""
import argparse
import csv
import hashlib
import json
import os
import sys
from pathlib import Path

from raw_ingesta import CAMPOS, perfilar

TABLA = "de_sube_1raw.transporte_sube_usos"
COLUMNAS = tuple(c.lower() for c in CAMPOS)
SQL = f"""
WITH ins AS (
 INSERT INTO {TABLA} ({','.join(COLUMNAS)},fecha_proceso,id_lote,nro_fila)
 SELECT {','.join(f'value->>{i}' for i in range(len(CAMPOS)))},
        %s, %s, lpad((%s::bigint+ordinality)::text,9,'0')
 FROM jsonb_array_elements(%s::jsonb) WITH ORDINALITY
 ON CONFLICT (id_lote,nro_fila) DO NOTHING
 RETURNING 1
)
SELECT COUNT(*) FROM ins
"""
SQL_HASH = f"""
SELECT COUNT(*), md5(string_agg(md5(array_to_json(ARRAY[{','.join(COLUMNAS)}])::text),
                               '' ORDER BY nro_fila))
FROM {TABLA}
WHERE id_lote=%s
"""


def lotes_csv(path: Path, size: int = 20000):
    """Devuelve grupos de filas sin cast, trim, normalización ni deduplicación."""
    with path.open("r", encoding="utf-8-sig", newline="") as f:
        reader = csv.reader(f, strict=True)
        header = next(reader, [])
        if tuple(c.strip().upper() for c in header) != CAMPOS:
            raise ValueError("Encabezado inesperado.")
        batch = []
        for row in reader:
            if len(row) != len(CAMPOS):
                raise ValueError("Registro CSV incompleto.")
            batch.append(row)
            if len(batch) == size:
                yield batch
                batch = []
        if batch:
            yield batch


def huella_filas(batch, digest):
    for row in batch:
        encoded = json.dumps(row, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        digest.update(hashlib.md5(encoded).hexdigest().encode("ascii"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--file", type=Path, required=True)
    parser.add_argument("--year", type=int, required=True)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    try:
        perfil = perfilar(args.file, args.year)
        digest = hashlib.md5()
        if args.dry_run:
            for batch in lotes_csv(args.file):
                huella_filas(batch, digest)
            print(json.dumps({"filas": perfil.cantidad_registros, "sha256_csv": perfil.sha256,
                              "md5_filas": digest.hexdigest()}))
            return
        if os.environ.get("SUBE_ENV") != "development":
            raise ValueError("Se requiere SUBE_ENV=development; no ejecutar en producción.")
        import psycopg
        with psycopg.connect(os.environ["SUBE_DATABASE_URL"], connect_timeout=15) as con:
            # La carga completa queda en una transacción: el hash final controla todos los campos.
            con.execute("SELECT pg_advisory_xact_lock(hashtextextended(%s, 0))", (perfil.sha256,))
            manifiesto = con.execute(
                """SELECT id_lote::text, to_char(fecha_proceso,'YYYYMMDD'), object_key
                   FROM ctl.control_archivos
                   WHERE sha256=%s AND estado='VERIFICADO' AND cantidad_registros=%s
                     AND tamano_bytes=%s""",
                (perfil.sha256, perfil.cantidad_registros, perfil.tamano_bytes)).fetchone()
            if not manifiesto or not manifiesto[2].startswith("prelanding/"):
                raise ValueError("No existe manifiesto de PRELANDING verificado para este archivo.")
            id_lote, fecha_proceso, _ = manifiesto
            offset = insertadas = 0
            for batch in lotes_csv(args.file):
                huella_filas(batch, digest)
                datos = json.dumps(batch, ensure_ascii=False, separators=(",", ":"))
                (n,) = con.execute(SQL, (fecha_proceso, id_lote, offset, datos)).fetchone()
                insertadas += n
                offset += len(batch)
            filas, md5_filas = con.execute(SQL_HASH, (id_lote,)).fetchone()
            if filas != perfil.cantidad_registros or md5_filas != digest.hexdigest():
                raise ValueError("Conciliación de filas o hash de valores no coincide; rollback.")
        print(json.dumps({"lote":id_lote,"filas":filas,"insertadas":insertadas,
                          "md5_filas":md5_filas}, ensure_ascii=False))
    except Exception as exc:
        print(f"Error en 1RAW ({type(exc).__name__}); no se confirma la nueva carga.", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
