# PRELANDING y 1RAW — 24/12/2026

Separación acordada: PRELANDING conserva los bytes originales; 1RAW permite consultar todas las filas como TEXT. El cast y la limpieza se reservan para 2CUR.

## Nomenclatura por ambiente

| Capa | DESA | PROD (propuesta, no desplegada) |
|---|---|---|
| PRELANDING | Bucket privado / prelanding/sube/anio=.../sha256=... | Mismo patrón, rama production aislada |
| 1RAW | de_sube_1raw.transporte_sube_usos | pr_sube_1raw.transporte_sube_usos |
| 2CUR | de_sube_2cur | pr_sube_2cur |
| 3REF | de_sube_3ref | pr_sube_3ref |
| 4CON | de_sube_4con | pr_sube_4con |
| DM | de_sube_datamart | pr_sube_datamart |

El esquema técnico ctl.control_archivos ya existente continúa como manifiesto de PRELANDING. Los esquemas con/dm/ctl iniciales no se renombraron ni se borraron. Las capas 2CUR y posteriores aún son propuesta, se ajustarán con sus migraciones y roles respectivos.

## Validación real

- PRELANDING: objeto privado en la rama development, con ruta `prelanding/sube/anio=2026/sha256=9dd999760f9f2f38ded5ebb380016b0c3979de71386e016b4445895755c9f0c8/dat-ab-usos-2026.csv`. GET verificado: 69.527.570 bytes y mismo SHA-256.
- El manifiesto apunta al nuevo objeto PRELANDING; la primera copia, bajo raw/, quedó como copia anterior no referenciada. No se borró ningún objeto.
- 1RAW: `de_sube_1raw.transporte_sube_usos`. 592.401 filas, un lote, fecha_proceso `20261224`, dia_transporte desde `2026-01-01` hasta `2026-12-22`. Conteo de jurisdicción vacía: 2.492; suma consultando cantidad como BIGINT: 3.447.720.912.
- 13 columnas TEXT, 13 comentarios de columna y comentario de tabla. Los diez campos fuente preservan su contenido, incluidos espacios, blancos y caracteres especiales. Los tres técnicos son id_lote, nro_fila y fecha_proceso como texto.
- Huella MD5 ordenada de los diez campos originales por nro_fila: `1613435dc47c5f11440d9939b994a84b`, idéntica en el archivo parseado y en PostgreSQL. El MD5 se usa solamente como conciliación de contenido; SHA-256 identifica el archivo.
- Tamaño de tabla con índice: 146 MB. Monitorear tamaño antes de materializar más capas o años; límite PostgreSQL Free 1 GB.
- Carga remota validada por lotes de 20.000 mediante el controlador oficial Neon HTTP; la conexión TCP de Python desde el entorno de nube sigue sin resolverse. El script Python raw_tabla.py se ejecutó en dry-run sobre el CSV completo y corroboró la misma huella. La ejecución conectada del script Python queda para una red con acceso TCP; no confundirla con la carga HTTP que sí se verificó.
- Producción intacta y sin tabla DESA.

## Consultas (en desa-sube)

```sql
SELECT * FROM de_sube_1raw.transporte_sube_usos LIMIT 100;

SELECT COUNT(*) AS cantidad_registros,
       MIN(dia_transporte) AS fecha_desde,
       MAX(dia_transporte) AS fecha_hasta,
       SUM(CAST(cantidad AS BIGINT)) AS cantidad_usos
FROM de_sube_1raw.transporte_sube_usos;

SELECT column_name, data_type
FROM information_schema.columns
WHERE table_schema='de_sube_1raw'
  AND table_name='transporte_sube_usos'
ORDER BY ordinal_position;
```

Para el comentario de cada campo, abrir la tabla en DBeaver o consultar pg_attribute y col_description.

## Ejecución Python

Después de configurar las variables de desarrollo de docs/RAW.md, validar primero el archivo local:

```powershell
.\.venv\Scripts\python.exe scripts/raw_tabla.py --file "C:\ruta\dat-ab-usos-2026.csv" --year 2026 --dry-run
```

La ejecución sin dry-run requiere que el archivo tenga un manifiesto PRELANDING verificado. Carga los registros en una transacción, sin cast ni limpieza, con PK (id_lote,nro_fila) y conciliación completa de hash. Repetir un mismo lote no agrega registros nuevos. Antes de automatizar, validar la ejecución Python conectada, fijar retención y prevenir exceso de cuota.
