"""Pruebas offline de RAW. No requieren credenciales ni modifican Neon."""
import io
import tempfile
import unittest
from contextlib import nullcontext
from pathlib import Path

from botocore.exceptions import ClientError
from scripts.raw_ingesta import CAMPOS, SQL_EXISTENTE, SQL_INSERT, ingerir, perfilar, asegurar_objeto

CAB = ",".join(CAMPOS)
FILA = '2026-01-01,"Empresa",001,SI,COLECTIVO,NACIONAL,JN,SD,20,NO'


class FakeS3:
    def __init__(self):
        self.objects = {}
        self.uploads = 0
        self.downloads = 0

    def head_object(self, Bucket, Key):
        if Key not in self.objects:
            raise ClientError({"Error": {"Code": "NoSuchKey"}}, "HeadObject")
        body, meta = self.objects[Key]
        return {"ContentLength": len(body), "Metadata": meta}

    def put_object(self, Bucket, Key, Body, ContentLength, ContentType, Metadata):
        assert Key not in self.objects, "Intento de sobrescribir RAW"
        data = Body.read()
        assert len(data) == ContentLength
        self.objects[Key] = (data, Metadata)
        self.uploads += 1

    def get_object(self, Bucket, Key):
        self.downloads += 1
        return {"Body": io.BytesIO(self.objects[Key][0])}


class FakeDB:
    def __init__(self):
        self.data = {}
        self.result = None

    def transaction(self):
        return nullcontext()

    def cursor(self):
        return nullcontext(self)

    def execute(self, sql, params):
        self.result = None
        if sql == SQL_EXISTENTE:
            self.result = self.data.get(params[0])
        elif sql == SQL_INSERT:
            lote, sha, anio, _, _, tamano, filas, desde, hasta, bucket, key = params
            if sha not in self.data:
                self.data[sha] = (lote, anio, tamano, filas, desde, hasta, bucket, key)
                self.result = (lote,)
        else:
            assert "pg_advisory_xact_lock" in sql

    def fetchone(self):
        return self.result


class RawTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.path = Path(self.tmp.name) / "dat-ab-usos-2026.csv"
        self.path.write_bytes((CAB + "\r\n" + FILA + "\r\n").encode("utf-8"))
        self.s3 = FakeS3()
        self.db = FakeDB()
        self.bucket = "sube-datalake"

    def tearDown(self):
        self.tmp.cleanup()

    def test_perfil(self):
        p = perfilar(self.path, 2026)
        self.assertEqual(p.cantidad_registros, 1)
        self.assertEqual(str(p.fecha_transporte_desde), "2026-01-01")
        self.assertIn(p.sha256, p.object_key)

    def test_ingesta_y_reproceso(self):
        p = perfilar(self.path, 2026)
        a = ingerir(self.db, self.s3, self.bucket, self.path, p, "https://example.org/file.csv")
        b = ingerir(self.db, self.s3, self.bucket, self.path, p, "https://example.org/file.csv")
        self.assertEqual(a["estado"], "VERIFICADO")
        self.assertEqual(b["estado"], "YA_VERIFICADO")
        self.assertEqual(a["id_lote"], b["id_lote"])
        self.assertEqual(self.s3.uploads, 1)
        self.assertEqual(self.s3.downloads, 1)
        self.assertEqual(len(self.db.data), 1)
        self.assertEqual(self.s3.objects[p.object_key][0], self.path.read_bytes())

    def test_reconciliar_objeto_sin_manifiesto(self):
        p = perfilar(self.path, 2026)
        self.s3.objects[p.object_key] = (self.path.read_bytes(), {})
        r = ingerir(self.db, self.s3, self.bucket, self.path, p, "https://example.org/file.csv")
        self.assertEqual(r["objeto"], "REUTILIZADO")
        self.assertEqual(self.s3.uploads, 0)
        self.assertEqual(self.s3.downloads, 1)
        self.assertEqual(len(self.db.data), 1)

    def test_corrupto_no_sobrescribe(self):
        p = perfilar(self.path, 2026)
        self.s3.objects[p.object_key] = (b"x" * p.tamano_bytes, {})
        with self.assertRaisesRegex(ValueError, "no coincide"):
            asegurar_objeto(self.s3, self.bucket, self.path, p, False)
        self.assertEqual(self.s3.uploads, 0)

    def test_manifiesto_sin_objeto_detiene(self):
        p = perfilar(self.path, 2026)
        with self.assertRaisesRegex(ValueError, "manifiesto existe"):
            asegurar_objeto(self.s3, self.bucket, self.path, p, True)
        self.assertEqual(self.s3.uploads, 0)

    def test_header_invalido(self):
        self.path.write_text("foo,bar\n1,2\n")
        with self.assertRaisesRegex(ValueError, "encabezado"):
            perfilar(self.path, 2026)

    def test_anio_invalido(self):
        with self.assertRaisesRegex(ValueError, "fuera de año"):
            perfilar(self.path, 2025)

    def test_registro_incompleto(self):
        self.path.write_text(CAB + "\n" + "2026-01-01,Empresa\n")
        with self.assertRaisesRegex(ValueError, "campos"):
            perfilar(self.path, 2026)

    def test_version_distinta(self):
        a = perfilar(self.path, 2026)
        self.path.write_text(CAB + "\n" + FILA.replace(",20,", ",21,") + "\n")
        b = perfilar(self.path, 2026)
        self.assertNotEqual(a.sha256, b.sha256)
        self.assertNotEqual(a.object_key, b.object_key)


if __name__ == "__main__":
    unittest.main()
