# SUBE | Ingeniería de datos

Proyecto de portfolio para analizar el uso del transporte público argentino con datos abiertos de la red SUBE. El objetivo es construir un pipeline reproducible con capas RAW, CUR, REF, CON y DM, controles de calidad, PostgreSQL y visualizaciones en Streamlit.

**Estado al 24/12/2026 (desarrollo):** PRELANDING, 1RAW y 2CUR verificadas con el CSV completo: 592.401 filas conciliadas, 84 casos marcados para revisión y 0 diferencias de cantidad/fecha por fila. Tarjetas SUBE (84.120 filas) y calendario oficial (35 eventos) incorporados y conciliados hasta 2CUR, con controles de calidad. [Guía de curado de fuentes](docs/2CUR_FUENTES.md). [3REF semilla implementada](docs/3REF.md): 7 tablas, 592.401 usos y 84.120 tarjetas conciliadas; replay 0 insertadas. [4CON y DM implementados](docs/4CON_DM.md): dos vistas CON, cinco tablas y dos vistas DM, conciliadas. [Dashboard Streamlit](docs/DASHBOARD.md) implementado y probado con datos simulados; [dashboard público y conectado](https://sube-movilidad-gp.streamlit.app/), probado con datos reales. Automatización pendiente. [Guía de 2CUR](docs/2CUR.md) · [Fuentes adicionales](docs/FUENTES_ADICIONALES.md). Producción permanece intacta. [Guía de PRELANDING](docs/RAW.md) · [Guía de 1RAW y nomenclatura DESA/PROD](docs/1RAW.md).

## 1. Fuente y alcance

- [Catálogo oficial de la Secretaría de Transporte](https://datos.transporte.gob.ar/dataset/sube-cantidad-de-transacciones-usos-por-fecha).
- [Recurso 2026 y diccionario](https://datos.transporte.gob.ar/dataset/sube-cantidad-de-transacciones-usos-por-fecha/archivo/cccb523a-c752-420c-9021-899f215459d4).
- [CSV oficial de 2026](https://archivos-datos.transporte.gob.ar/upload/Dat_Ab_Usos/dat-ab-usos-2026.csv).
- Fuente: Dirección Nacional de Desarrollo Tecnológico, Ministerio de Transporte; licencia [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). El catálogo declara actualización diaria.
- El insumo analizado es una copia descargada el 24/12/2026. Su hash y sus cifras refieren exclusivamente a esa revisión, no identifican al CSV dinámico de forma permanente. No contiene identificadores personales ni registros individuales de viaje.
- La medida es **cantidad de usos/transacciones netas**, no pasajeros únicos.

## 2. Perfilado real del input

| Control | Resultado |
|---|---:|
| Archivo | `dat-ab-usos-2026.csv` |
| Tamaño (bytes) | 69.527.570 |
| Formato | CSV UTF-8, delimitado por comas; encabezados en mayúsculas |
| SHA-256 | `9dd999760f9f2f38ded5ebb380016b0c3979de71386e016b4445895755c9f0c8` |
| Filas, sin encabezado | 592.401 |
| Columnas | 10 |
| Días distintos | 356 |
| Fecha desde / hasta | 2026-01-01 / 2026-12-22 |
| Días intermedios faltantes | 0 |
| Duplicados exactos excedentes | 0 |
| Cantidades inválidas, negativas o vacías | 0 |
| Cantidades cero | 19 (tren) |
| Suma de cantidad | 3.447.720.912 |
| Dato preliminar SI / NO | 37.434 / 554.967 |
| Empresas / líneas distintas | 353 / 2.177 |
| Combinaciones de servicio normalizadas | 2.492 |

La suma total supera el límite de un entero de 32 bits. Utilizar BIGINT (y agregaciones seguras) para las cantidades. El archivo contiene 582.042 filas de colectivo, 5.767 de tren, 2.492 de subte y 2.100 de lanchas; los conteos son filas agregadas, no viajes.

### Diccionario y tipos implementados para CUR

| Campo original | Campo destino | Tipo | Regla basada en evidencia |
|---|---|---|---|
| DIA_TRANSPORTE | fecha_transporte | DATE | Fecha de negocio que informa el origen; ISO válida, no vacía. |
| NOMBRE_EMPRESA | nombre_empresa | VARCHAR(128) | Normalizar Unicode NFC, espacios (incl. no separables) y mayúsculas. Mantener valor original en RAW. |
| LINEA | linea | VARCHAR(64) | Conservar códigos alfanuméricos y ceros; normalizar espacios. |
| AMBA | amba | BOOLEAN | SI/NO. |
| TIPO_TRANSPORTE | tipo_transporte | VARCHAR(16) | COLECTIVO, TREN, SUBTE, LANCHAS observados. Nuevas categorías se revisan. |
| JURISDICCION | jurisdiccion | VARCHAR(16) nullable | NACIONAL, PROVINCIAL, MUNICIPAL, C.A.B.A; vacío en subte. |
| PROVINCIA | provincia | VARCHAR(32) nullable | JN indica jurisdicción nacional, no una provincia geográfica. |
| MUNICIPIO | municipio | VARCHAR(64) nullable | SD/SN son códigos del origen, no municipios reales. |
| CANTIDAD | cantidad | BIGINT | Entero no vacío. Cero válido; negativos futuros se investigan por tratarse de una medida neta. |
| DATO_PRELIMINAR | dato_preliminar | BOOLEAN | SI/NO; conservarlo para reconocer revisiones y advertir al usuario. |

Los campos jurisdicción, provincia y municipio tienen 2.492 blancos cada uno, exclusivamente de SUBTE. No imputarlos ni confundirlos con SD, SN o JN. La normalización de espacios modifica 23.665 nombres de empresa y 1.528 líneas, sin generar duplicados bajo la clave candidata completa.

### Fechas y trazabilidad de proceso

- `fecha_transporte` (DATE): fecha de negocio de la fila, proveniente de `DIA_TRANSPORTE`. Integra la clave del hecho junto con `id_servicio`.
- `fecha_proceso` (VARCHAR(8), YYYYMMDD en RAW/CUR): fecha de la ejecución que ingiere/procesa el registro, no forma parte de la clave de negocio. Se conserva también en el manifiesto del lote.
- `ts_actualizacion` (TIMESTAMPTZ): instante de la última inserción o cambio efectivo del registro, almacenado en UTC.
- `id_lote`: identificador que enlaza filas, resultado de controles y archivo RAW con su SHA-256. Un reproceso sin cambios en el contenido no duplica hechos.

### Granularidad y controles de claves

| Clave examinada (tras normalizar texto) | Filas duplicadas excedentes |
|---|---:|
| día + línea | 59.302 |
| día + empresa + línea | 42 |
| día + empresa + línea + tipo | 42 |
| día + empresa + línea + tipo + jurisdicción + provincia + municipio + AMBA | 0 |

**Granularidad candidata:** una fila diaria por combinación completa de servicio. La firma del servicio se deriva de sus siete atributos sin cantidad ni estado preliminar; serializar valores de forma inequívoca, incluyendo los nulos. Revalidar unicidad en cada versión; preservar y marcar conflictos en CUR antes de construir el hecho vigente en REF. No eliminar registros arbitrariamente.

En diciembre hay 37.182 filas preliminares; otras 252 aparecen en meses anteriores (febrero, marzo, mayo, junio, septiembre y octubre). Por tanto, una carga basada solo en la última fecha perdería correcciones históricas.

## 3. Arquitectura propuesta

```mermaid
flowchart LR
  A[CSV oficial] --> L[PRELANDING: objeto inmutable]
  L --> R[1RAW: PostgreSQL todo TEXT]
  R --> C[2CUR: datos tipados]
  C --> F[3 REF: dimensiones y hechos]
  F --> P[4 CON: PostgreSQL]
  P --> M[5 DM: agregados]
  M --> S[Streamlit]
  O[Control: manifiesto, calidad y conciliación] --- R
  O --- C
  O --- F
  O --- P
  O --- M
```

| Capa | Almacenamiento | Producto / responsabilidad |
|---|---|---|
| PRELANDING | Neon Object Storage privado | Copia exacta del CSV; archivo por año y hash. Manifiesto con URL, tamaño, SHA-256, fecha de descarga y estado. |
| 1RAW | PostgreSQL `de_sube_1raw` / `pr_sube_1raw` | `transporte_sube_usos`: los 10 campos originales TEXT y 3 campos técnicos TEXT. Sin casteos ni limpieza. |
| 2CUR | PostgreSQL `de_sube_2cur` (DESA implementado), `pr_sube_2cur` futuro | `transporte_sube_usos`: los 10 campos tipados, 3 técnicos, id_servicio, flag_revision y motivo_revision. Validación previa, trazabilidad, preservación de casos dudosos. |
| 3REF | `de_sube_3ref` implementado / `pr_sube_3ref` futuro | Dimensiones fecha, servicio, segmento; hechos diarios usos y tarjetas; calendario y puente local. PK/FK, hash, linaje y conciliación de lotes semilla. |
| 4CON | `de_sube_4con` implementado / `pr_sube_4con` futuro | Vistas `vw_usos_diarios` y `vw_tarjetas_diarias` enriquecidas con dimensiones/calendario; sin duplicación física de hechos. |
| DM | `de_sube_datamart` implementado / `pr_sube_datamart` futuro | Cinco agregados físicos y dos vistas complementarias. Totales, proporción preliminar, promedios, variación diaria y cobertura conjunta. |
| CTL | PostgreSQL esquema `ctl` | Manifiesto de fuentes, ejecuciones, métricas DQ, conciliación por partición y revisiones. |

El modelo de servicio conserva jurisdicción, provincia, municipio y AMBA: no interpreta JN como provincia, ni atribuye a subtes ubicaciones inexistentes. El identificador estable no se basa únicamente en la descripción de una línea. El alcance inicial es 2026; su huella PostgreSQL se medirá antes de aceptar la carga completa.

### Diccionario de datos y comentarios obligatorios

Antes de ejecutar cualquier DDL, cada tabla tendrá documentado su objetivo, granularidad, origen, clave primaria/foránea y responsable lógico de carga. Cada campo tendrá su nombre, tipo, nulabilidad, significado, campo/capa de origen, transformación o regla de negocio, y restricciones o valores válidos cuando apliquen. Se distinguirán valores faltantes, códigos especiales y campos técnicos.

En PostgreSQL, cada tabla y cada columna de las capas de datos y `ctl` tendrá comentarios persistentes mediante `COMMENT ON TABLE` y `COMMENT ON COLUMN`, visibles desde DBeaver y el catálogo. Las columnas técnicas (`fecha_proceso`, `fecha_transporte`, `id_lote`, `hash_registro`, `ts_actualizacion`) no serán excepciones. Para RAW, CUR y REF, el diccionario versionado mantendrá el equivalente y su linaje. La validación del despliegue comprobará que no queden tablas ni columnas propias sin comentario. El diccionario se actualizará en el mismo commit que los cambios de esquema.

### Calidad, reconciliación y actualizaciones

1. Descargar con timeout y validar respuesta, encabezados, codificación, tamaño y contenido antes de aceptar un insumo. Un HTTP 503 no representa cero datos.
2. Identificar cada versión por SHA-256. Reintentar no vuelve a cargar el mismo archivo.
3. Comparar el archivo nuevo con particiones históricas mediante hashes/filas y totales; procesar días afectados, no solo los más recientes.
4. Mantener RAW sin modificaciones. En CUR, validar y detener lotes inválidos, conservar blancos semánticos y normalizaciones; en REF detectar conflictos de clave, sin DISTINCT para ocultarlos.
5. Como referencia para **esta copia**, las 592.401 filas y 3.447.720.912 transacciones deben conciliarse entre capas (o explicar cualquier rechazo/diferencia), también por fecha, modo y AMBA.
6. Validar integridad referencial, conteos, suma, cobertura de fechas y flags preliminares antes de publicar. Aplicar UPSERT SCD1 del hecho cuando cambie la cantidad o el estado. No asumir bajas si una descarga es parcial o falla.
7. Refrescar DM únicamente tras una carga exitosa. GitHub Actions programará el proceso más adelante; Airflow local en Docker servirá para orquestación y práctica.

### Visualización prevista

Serie temporal de usos por modo; comparación entre AMBA y resto; distribución por jurisdicción; ranking de servicios; filtros de fecha; marcador de datos preliminares y fecha de actualización. No calcular pasajeros únicos, viajes individuales ni geografía desconocida.

## 4. Entorno y seguridad

Python 3.12, Git, Docker Desktop con WSL2, DBeaver, Pandas, PyArrow, DuckDB (transformación Parquet), PostgreSQL 17 en Neon y Streamlit Community Cloud. Python y dependencias se fijarán en el proyecto; se comprobará PySpark cuando aporte a las cargas.

- Infraestructura preparada: base `sube`, bucket privado `sube-datalake`; esquemas `con`, `dm`, `ctl`. Credenciales excluidas del repositorio.
- `sube_owner`: administración/migraciones. `sube_etl`: DML en con/dm/ctl. `sube_dashboard`: solo lectura en dm. Probar cambios en una rama de desarrollo antes de producción.
- Límites de referencia del plan gratuito: 1 GB de PostgreSQL, 5 GB de Object Storage y 5 GB de transferencia pública por proyecto al mes ([planes Neon](https://neon.com/docs/introduction/plans), [Object Storage](https://neon.com/docs/storage/overview)). No contratar ampliaciones automáticamente.
- La conversión local **de prueba** de las 592.401 filas tipadas a un único Parquet Zstd ocupó 2.140.158 bytes. Es una referencia, no una garantía del tamaño particionado ni del tamaño de tablas e índices. Limitar descargas repetidas y acordar la retención RAW antes de automatizar.
- Guardar los secretos del ETL y del dashboard en sus respectivos gestores, nunca en código ni archivos versionados.

## 5. Próximo paso

[PRELANDING y 1RAW verificadas en desarrollo](docs/1RAW.md): confirmar ejecución conectada Python desde la notebook cuando estén configurados los secretos, acordar retención. [2CUR implementada y conciliada](docs/2CUR.md). [Tarjetas y calendario incorporados a PRELANDING/1RAW](docs/FUENTES_ADICIONALES.md). [2CUR de ambas fuentes completada](docs/2CUR_FUENTES.md). [3REF validada](docs/3REF.md). [4CON y DM validados](docs/4CON_DM.md). [Dashboard Streamlit](docs/DASHBOARD.md) desarrollado; [publicado y verificado](https://sube-movilidad-gp.streamlit.app/); validar una segunda revisión real antes de automatizar UPSERT SCD1 y refresco del DM. La base DESA ocupa 618 MiB, cuidar duplicación de snapshots. Todavía no hay automatización activa ni datos publicados en producción.
