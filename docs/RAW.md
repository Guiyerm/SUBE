# PRELANDING | carga y control de archivos

**Actualización:** La nomenclatura final distingue PRELANDING (archivo original) de [1RAW consultable en PostgreSQL](1RAW.md). El registro histórico de la primera carga sigue debajo. El manifiesto ya apunta a `prelanding/`; la copia anterior `raw/` se conserva sin referencia. Los comandos de ingesta actuales usan PRELANDING, no el prefijo antiguo.

**Rama Git:** `desarrollo/raw`. **Rama Neon:** `development` (hija de producción). No aplicar esta prueba a `production`.

## Objetivo

Conservar el CSV de origen byte a byte en un bucket privado. Cada versión se identifica por SHA-256. Crear el manifiesto `ctl.control_archivos` solo después de confirmar tamaño y hash del objeto recuperado. El archivo original no se guarda en Git.

## Evidencia de integración en desarrollo (24/12/2026)

- CSV: `dat-ab-usos-2026.csv`.
- Tamaño: 69.527.570 bytes; registros: 592.401.
- Fecha de proceso: 2026-12-24; fechas de transporte: 2026-01-01 a 2026-12-22.
- SHA-256: `9dd999760f9f2f38ded5ebb380016b0c3979de71386e016b4445895755c9f0c8`.
- Clave S3: `raw/sube/anio=2026/sha256=9dd999760f9f2f38ded5ebb380016b0c3979de71386e016b4445895755c9f0c8/dat-ab-usos-2026.csv`.
- Bucket `sube-datalake`: privado; desarrollo tiene 1 objeto. Producción tiene 0.
- Se ejecutó el DDL como propietario en development. Los permisos de lectura e inserción del rol ETL están activos.
- PUT por URL firmada: HTTP 200, 69.527.570 bytes. GET completo: mismo tamaño y mismo SHA-256.
- Manifiesto: primera inserción como rol ETL confirmó 1 fila; repetir la inserción con `ON CONFLICT DO NOTHING` devolvió 0 filas nuevas; el total permanece en 1 versión, 592.401 registros.
- Comentarios: 1 tabla comentada y 14/14 columnas comentadas.
- En producción, `ctl.control_archivos` todavía no existe. No se hizo ninguna publicación.

## Ejecución local reproducible

Clonar la rama de desarrollo en una carpeta de proyectos de la notebook, no en system32:

```powershell
git clone --branch desarrollo/raw https://github.com/Guiyerm/SUBE.git
cd SUBE
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe -m unittest discover -s tests -v
.\.venv\Scripts\python.exe scripts/raw_ingesta.py --file "C:\ruta\dat-ab-usos-2026.csv" --year 2026 --dry-run
```

El modo `--dry-run` lee el CSV completo, calcula perfil y hash, y no necesita conexión. Validar que los valores coincidan con el archivo analizado; una versión nueva tendrá otro hash.

Para la ejecución conectada, configurar estas variables en el entorno del proceso desde los gestores de secretos, no dentro del repositorio ni del script:

| Variable | Valor / procedencia |
|---|---|
| SUBE_ENV | development |
| SUBE_DATABASE_URL | Connection string de Neon development, base sube, rol sube_etl, SSL requerido. Para transacciones, preferir conexión directa. |
| AWS_ENDPOINT_URL_S3 | Endpoint de Object Storage de development |
| AWS_REGION | us-east-1 |
| AWS_ACCESS_KEY_ID | Credencial S3 de development, ámbito de lectura/escritura |
| AWS_SECRET_ACCESS_KEY | Secreto S3 del mismo ámbito |
| SUBE_BUCKET | sube-datalake (valor predeterminado) |

Obtener las credenciales directamente en Neon y mantenerlas privadas. Confirmar que base y bucket pertenezcan a la misma rama. No crear credenciales permanentes adicionales sin necesidad. Una vez configuradas, repetir el comando anterior sin `--dry-run`.

La implementación serializa por hash mediante un bloqueo transaccional de PostgreSQL, usa la clave de objeto derivada del contenido y nunca sobrescribe una versión encontrada por esa clave. Si una subida se confirmó pero la inserción falló, la próxima ejecución relee el objeto, comprueba sus bytes y completa el manifiesto. Si falta el objeto de un manifiesto verificado, o difiere el contenido, detiene el proceso. Ante una reejecución verificada con metadato SHA-256 y tamaño coincidentes, evita descargar de nuevo; los objetos sin ese metadato se verifican por GET completo.

**Alcance de pruebas:** perfilado real del CSV completo desde el comando Python (592.401 filas y SHA-256 correcto); 9 tests offline de perfilado, reutilización, idempotencia, corrupción y entradas inválidas. Las pruebas de almacenamiento y manifiesto en Neon se realizaron en forma separada con URL firmada y SQL porque la conexión TCP/DNS de PostgreSQL desde el entorno de trabajo en nube no resolvió el host. La ejecución Python conectada completa permanece pendiente de validación desde una red que alcance PostgreSQL. Nunca afirmar que el script conectado ya corrió de punta a punta.

## Consultas de validación DBeaver

Conectar a **development**, no a producción. Abrir un editor SQL en `sube`:

```sql
SELECT id_lote, nombre_archivo, fecha_proceso, fecha_transporte_desde,
       fecha_transporte_hasta, cantidad_registros, tamano_bytes, estado
FROM ctl.control_archivos;

SELECT COUNT(*) AS versiones, SUM(cantidad_registros) AS registros,
       SUM(tamano_bytes) AS bytes
FROM ctl.control_archivos;

SELECT obj_description('ctl.control_archivos'::regclass) AS comentario_tabla;
SELECT attname AS campo, col_description(attrelid, attnum) AS comentario
FROM pg_attribute
WHERE attrelid = 'ctl.control_archivos'::regclass
  AND attnum > 0 AND NOT attisdropped
ORDER BY attnum;
```

Resultados esperados para la carga registrada: 1 versión, 592.401 registros y 69.527.570 bytes. Los 14 comentarios deben estar presentes.

La fuente responde HTTP 503 desde algunas redes. Por ahora la ingesta usa el CSV descargado localmente. No hay automatización activa; la recuperación y monitoreo de la fuente se implementarán antes de automatizar. La política de retención se acordará antes de crear cargas recurrentes.
