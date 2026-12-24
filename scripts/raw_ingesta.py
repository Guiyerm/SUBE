"""Ingesta PRELANDING de SUBE: copia original, manifiesto y reejecución segura."""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import os
import re
import sys
import uuid
from dataclasses import asdict, dataclass
from datetime import date
from pathlib import Path

CAMPOS = (
    "DIA_TRANSPORTE", "NOMBRE_EMPRESA", "LINEA", "AMBA",
    "TIPO_TRANSPORTE", "JURISDICCION", "PROVINCIA", "MUNICIPIO",
    "CANTIDAD", "DATO_PRELIMINAR",
)
CHUNK = 1024 * 1024
BUCKET_DEFAULT = "sube-datalake"


@dataclass(frozen=True)
class Perfil:
    anio_origen: int
    nombre_archivo: str
    sha256: str
    tamano_bytes: int
    cantidad_registros: int
    fecha_transporte_desde: date
    fecha_transporte_hasta: date

    @property
    def object_key(self) -> str:
        return (f"prelanding/sube/anio={self.anio_origen}/sha256={self.sha256}/"
                f"dat-ab-usos-{self.anio_origen}.csv")


def hash_stream(stream) -> tuple[str, int]:
    digest, total = hashlib.sha256(), 0
    while True:
        block = stream.read(CHUNK)
        if not block:
            break
        digest.update(block)
        total += len(block)
    return digest.hexdigest(), total


def perfilar(path: Path, anio: int) -> Perfil:
    """Lee todos los registros, sin modificar ni desduplicar los bytes."""
    stat = path.stat()
    with path.open("rb") as stream:
        sha, tamano = hash_stream(stream)
    minimo = maximo = None
    registros = 0
    with path.open("r", encoding="utf-8-sig", newline="") as stream:
        reader = csv.reader(stream, strict=True)
        encabezado = next(reader, [])
        if tuple(c.strip().upper() for c in encabezado) != CAMPOS:
            raise ValueError("El encabezado no coincide con el contrato de SUBE.")
        for row in reader:
            if len(row) != len(CAMPOS):
                raise ValueError(f"Cantidad de campos incorrecta en línea {reader.line_num}.")
            valor_fecha = row[0]
            if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", valor_fecha):
                raise ValueError(f"Fecha de transporte inválida en línea {reader.line_num}.")
            try:
                fecha = date.fromisoformat(valor_fecha)
            except ValueError:
                raise ValueError(f"Fecha de transporte inválida en línea {reader.line_num}.") from None
            if fecha.year != anio:
                raise ValueError(f"Fecha fuera de año en línea {reader.line_num}.")
            minimo = fecha if minimo is None else min(minimo, fecha)
            maximo = fecha if maximo is None else max(maximo, fecha)
            registros += 1
    if registros == 0:
        raise ValueError("CSV sin registros.")
    final = path.stat()
    if (stat.st_size, stat.st_mtime_ns) != (final.st_size, final.st_mtime_ns) or tamano != final.st_size:
        raise ValueError("El archivo cambió durante el perfilado; vuelva a procesar la copia estable.")
    return Perfil(anio, path.name, sha, tamano, registros, minimo, maximo)


def head(s3, bucket, key):
    """Solo 404 significa ausencia; fallos de red o permisos detienen la carga."""
    from botocore.exceptions import ClientError
    try:
        return s3.head_object(Bucket=bucket, Key=key)
    except ClientError as exc:
        code = str(exc.response.get("Error", {}).get("Code", ""))
        if code in {"404", "NoSuchKey", "NotFound"}:
            return None
        raise


def verificar_remoto(s3, bucket: str, perfil: Perfil) -> None:
    """Verifica exactamente el cuerpo recuperado, no ETag ni solo metadatos."""
    body = s3.get_object(Bucket=bucket, Key=perfil.object_key)["Body"]
    try:
        sha, tamano = hash_stream(body)
    finally:
        body.close()
    if (sha, tamano) != (perfil.sha256, perfil.tamano_bytes):
        raise ValueError("Contenido RAW remoto no coincide. No se confirma el lote.")


def asegurar_objeto(s3, bucket: str, path: Path, perfil: Perfil,
                    manifiesto_previo: bool) -> str:
    """No sobrescribe claves existentes. El llamador serializa por SHA en PostgreSQL."""
    objeto = head(s3, bucket, perfil.object_key)
    if objeto is None:
        if manifiesto_previo:
            raise ValueError("El manifiesto existe pero su objeto RAW no está disponible.")
        with path.open("rb") as stream:
            s3.put_object(Bucket=bucket, Key=perfil.object_key, Body=stream,
                          ContentLength=perfil.tamano_bytes, ContentType="text/csv",
                          Metadata={"sha256": perfil.sha256})
        verificar_remoto(s3, bucket, perfil)
        return "SUBIDO"
    if objeto["ContentLength"] != perfil.tamano_bytes:
        raise ValueError("Tamaño remoto inesperado; no se sobrescribe.")
    sha_meta = objeto.get("Metadata", {}).get("sha256")
    if sha_meta is not None and sha_meta != perfil.sha256:
        raise ValueError("Hash de metadatos remoto inesperado; no se sobrescribe.")
    # En reejecuciones de un lote ya verificado, HEAD con SHA y tamaño evita egress.
    # Si no hay manifiesto o la versión se subió sin metadatos, verificar el cuerpo.
    if not manifiesto_previo or sha_meta is None:
        verificar_remoto(s3, bucket, perfil)
    return "REUTILIZADO"


SQL_EXISTENTE = """
SELECT id_lote, anio_origen, tamano_bytes, cantidad_registros,
       fecha_transporte_desde, fecha_transporte_hasta, bucket, object_key
FROM ctl.control_archivos
WHERE sha256 = %s
"""
SQL_INSERT = """
INSERT INTO ctl.control_archivos (
    id_lote, sha256, anio_origen, nombre_archivo, url_origen, fecha_proceso,
    tamano_bytes, cantidad_registros, fecha_transporte_desde,
    fecha_transporte_hasta, bucket, object_key, estado
) VALUES (
    %s, %s, %s, %s, %s,
    (CURRENT_TIMESTAMP AT TIME ZONE 'America/Argentina/Buenos_Aires')::date,
    %s, %s, %s, %s, %s, %s, 'VERIFICADO'
)
ON CONFLICT (sha256) DO NOTHING
RETURNING id_lote
"""


def ingerir(con, s3, bucket: str, path: Path, perfil: Perfil, url_origen: str) -> dict:
    """Una transacción y un bloqueo por hash mantienen archivo/manifiesto idempotentes."""
    with con.transaction():
        with con.cursor() as cur:
            # Serializa los intentos concurrentes del mismo contenido.
            cur.execute("SELECT pg_advisory_xact_lock(hashtextextended(%s, 0))", (perfil.sha256,))
            cur.execute(SQL_EXISTENTE, (perfil.sha256,))
            anterior = cur.fetchone()
            esperado = (
                perfil.anio_origen, perfil.tamano_bytes, perfil.cantidad_registros,
                perfil.fecha_transporte_desde, perfil.fecha_transporte_hasta,
                bucket, perfil.object_key
            )
            if anterior and tuple(anterior[1:]) != esperado:
                raise ValueError("Manifiesto previo inconsistente con el archivo; revisar.")
            accion_objeto = asegurar_objeto(s3, bucket, path, perfil, bool(anterior))
            if anterior:
                return {"estado": "YA_VERIFICADO", "id_lote": str(anterior[0]),
                        "objeto": accion_objeto}
            lote = uuid.uuid4()
            cur.execute(SQL_INSERT, (
                lote, perfil.sha256, perfil.anio_origen, perfil.nombre_archivo,
                url_origen, perfil.tamano_bytes, perfil.cantidad_registros,
                perfil.fecha_transporte_desde, perfil.fecha_transporte_hasta,
                bucket, perfil.object_key
            ))
            registro = cur.fetchone()
            if not registro:
                raise RuntimeError("Inserción concurrente no esperada; revisar manifiesto y reintentar.")
            return {"estado": "VERIFICADO", "id_lote": str(registro[0]),
                    "objeto": accion_objeto}


def cli() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--file", type=Path, required=True)
    parser.add_argument("--year", type=int, required=True)
    parser.add_argument("--dry-run", action="store_true", help="Solo perfila, sin conectar ni escribir.")
    args = parser.parse_args()
    try:
        if not 2020 <= args.year <= 2100:
            raise ValueError("Año de recurso fuera de rango.")
        perfil = perfilar(args.file, args.year)
        salida = {**asdict(perfil), "object_key": perfil.object_key}
        if args.dry_run:
            print(json.dumps(salida, default=str, ensure_ascii=False, indent=2))
            return 0
        if os.environ.get("SUBE_ENV") != "development":
            raise ValueError("Esta versión requiere SUBE_ENV=development.")
        import boto3
        import psycopg
        from botocore.config import Config
        endpoint = os.environ["AWS_ENDPOINT_URL_S3"]
        if not endpoint.startswith("https://"):
            raise ValueError("El endpoint de almacenamiento debe usar HTTPS.")
        bucket = os.environ.get("SUBE_BUCKET", BUCKET_DEFAULT)
        s3 = boto3.client(
            "s3", endpoint_url=endpoint, region_name=os.environ["AWS_REGION"],
            aws_access_key_id=os.environ["AWS_ACCESS_KEY_ID"],
            aws_secret_access_key=os.environ["AWS_SECRET_ACCESS_KEY"],
            config=Config(signature_version="s3v4", s3={"addressing_style": "path"},
                          request_checksum_calculation="when_required",
                          response_checksum_validation="when_required",
                          connect_timeout=15, read_timeout=180,
                          retries={"mode": "standard", "max_attempts": 3}),
        )
        dsn = os.environ["SUBE_DATABASE_URL"]
        origen = ("https://archivos-datos.transporte.gob.ar/upload/Dat_Ab_Usos/"
                  f"dat-ab-usos-{args.year}.csv")
        with psycopg.connect(dsn, connect_timeout=15, autocommit=True) as con:
            salida.update(ingerir(con, s3, bucket, args.file, perfil, origen))
        print(json.dumps(salida, default=str, ensure_ascii=False, indent=2))
        return 0
    except (ValueError, FileNotFoundError, KeyError) as exc:
        print(f"Error de validación/configuración: {exc}", file=sys.stderr)
        return 1
    except Exception as exc:
        # No imprimir DSN, cabeceras firmadas ni tokens en logs públicos.
        print(f"Error de ingesta ({type(exc).__name__}); no se confirma un lote nuevo.",
              file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(cli())
