# Perfilado formal de 1RAW — SUBE

**Fecha de validación:** 24/12/2026. **Ambiente:** DESA, rama Neon development. **Tabla:** `de_sube_1raw.transporte_sube_usos`. **Lote:** `9ac94814-5599-4e93-9666-f0c84afab8c1`. Se ejecutaron consultas SELECT sobre el contenido realmente cargado en PostgreSQL. SQL reproducible: [01_perfilado_1raw.sql](../sql/validaciones/01_perfilado_1raw.sql).

## 1. Conciliación y cobertura

- PRELANDING: 592.401 registros. 1RAW: 592.401 registros; diferencia 0.
- Ordinales distintos: 592.401, del 000000001 al 000592401.
- Fechas de negocio: 01/01/2026 a 22/12/2026; 356 días esperados y presentes; 0 fechas faltantes. De 649 a 2.027 registros por día.
- Fecha de proceso: 20261224.
- 13 columnas TEXT, 13 comentarios, PK técnica `(id_lote, nro_fila)`.
- El hash ordenado de los diez valores fuente coincide con el del CSV: `1613435dc47c5f11440d9939b994a84b`.
- Se repitió la carga de 592.401 registros; se insertaron **0** filas nuevas.
- Suma de la medida sin aplicar reglas de depuración: **3.447.720.912**. No interpretar como personas ni como total definitivo (incluye registros preliminares).

## 2. Diccionario, tamaño y tipos propuestos para 2CUR

Las longitudes son observadas, no una garantía sobre futuras versiones. Caracteres y bytes UTF-8 pueden diferir. Los tamaños VARCHAR propuestos tienen holgura; si un nuevo valor supera el contrato, enviar a revisión y ampliar de manera controlada, nunca truncar. En 1RAW no modificar tipos ni valores.

| Campo RAW | Significado | Min–máx caracteres | Máx bytes | Nulos SQL | Cadenas vacías | Tipo objetivo CUR |
|---|---|---:|---:|---:|---:|---|
| `dia_transporte` | Fecha del servicio informada por el CSV | 10–10 | 10 | 0 | 0 | DATE |
| `nombre_empresa` | Nombre del operador; contiene espacios y caracteres especiales | 5–91 | 91 | 0 | 0 | VARCHAR(128) |
| `linea` | Código/descripción de línea, alfanumérico; no convertir a número | 1–35 | 35 | 0 | 0 | VARCHAR(64) |
| `amba` | Indicador de servicio AMBA SI/NO | 2–2 | 2 | 0 | 0 | BOOLEAN |
| `tipo_transporte` | Modo de transporte en dominio observado | 4–9 | 9 | 0 | 0 | VARCHAR(16) |
| `jurisdiccion` | Nivel de jurisdicción, incluye C.A.B.A; vacío legítimo para subte | 0–10 | 10 | 0 | 2.492 | VARCHAR(16) nullable |
| `provincia` | Provincia o código JN del origen | 0–19 | 19 | 0 | 2.492 | VARCHAR(32) nullable |
| `municipio` | Municipio o códigos SD/SN; vacío para subte | 0–28 | 29 | 0 | 2.492 | VARCHAR(64) nullable |
| `cantidad` | Transacciones de uso netas, no personas únicas | 1–6 | 6 | 0 | 0 | BIGINT |
| `dato_preliminar` | Indica si el dato puede ser revisado | 2–2 | 2 | 0 | 0 | BOOLEAN |
| `fecha_proceso` | Fecha local del proceso de ingesta, formato YYYYMMDD | 8–8 | 8 | 0 | 0 | VARCHAR(8) (regla de proyecto) |
| `id_lote` | UUID del manifiesto de PRELANDING; en RAW es TEXT | 36–36 | 36 | 0 | 0 | UUID |
| `nro_fila` | Ordinal del registro CSV en el lote; conserva 9 dígitos en RAW | 9–9 | 9 | 0 | 0 | BIGINT |

En CUR proponer nombre `fecha_transporte` en lugar de dia_transporte; mantener el original y la equivalencia en linaje. En PostgreSQL, DATE se valida como fecha real. Fecha de proceso sigue formato YYYYMMDD según el estándar acordado. Las columnas técnicas id_lote y nro_fila podrán tiparse sin modificar la fuente.

## 3. Dominios, formatos y datos anómalos

| Control | Resultado |
|---|---:|
| Fecha de transporte de formato/calendario inválido | 0 |
| Fecha de proceso inválida | 0 |
| Cantidad no convertible a BIGINT o no entera | 0 |
| Cantidades negativas | 0 |
| Cantidades iguales a cero | 19 (todas en tren) |
| Cantidad min / máx | 0 / 406.537 |
| AMBA fuera de SI/NO | 0 |
| DATO_PRELIMINAR fuera de SI/NO | 0 |
| TIPO_TRANSPORTE fuera de los 4 modos observados | 0 |
| UUID inválido / ordinal no válido | 0 / 0 |
| Caracteres de control o U+FFFD en nombre/línea/geografía | 0 |
| Empresa o línea igual a NULL, N/A, NA, NAN o SIN DATO | 0 |
| Filas con nombre de empresa normalizable | 23.665 |
| Filas con línea normalizable | 1.528 |
| Filas con espacio no separable (NBSP) en empresa | 3.197 |

Las normalizaciones se calculan con Unicode NFC, reemplazo de NBSP, compactación de espacios, trim y mayúsculas. Conservar RAW sin modificaciones; en CUR documentar la regla. No sumar los dos conteos de normalización como filas únicas: pueden solaparse. Cantidad cero no es un valor roto por sí mismo; mantenerla, sin imputación. Ejemplo: SOFSE - Roca, FFCC_ROCA_CAÑUELAS-MONTE, 28/01: 0 usos, dato definitivo.

350 filas presentan línea compuesta solamente por dígitos, ninguna con cero inicial en esta copia; la columna sigue siendo texto porque también hay códigos alfanuméricos. Hay 353 empresas, 2.177 líneas, 23 valores de provincia (incluye JN y vacío) y 95 valores de municipio (incluye SD, SN y vacío).

### Dominios

| Campo | Valores y número de filas |
|---|---|
| AMBA | SI 141.557; NO 450.844 |
| TIPO_TRANSPORTE | COLECTIVO 582.042; TREN 5.767; SUBTE 2.492; LANCHAS 2.100 |
| JURISDICCION | PROVINCIAL 308.955; MUNICIPAL 225.114; NACIONAL 46.165; C.A.B.A 9.675; vacío 2.492 |
| DATO_PRELIMINAR | SI 37.434; NO 554.967 |

### Geografía

Los 2.492 blancos en cada columna jurisdiccion, provincia y municipio pertenecen exclusivamente a las mismas filas de SUBTE, concordantes con el diccionario oficial. No hay blancos fuera de subte. No transformar JN, SD y SN en ubicaciones geográficas reales; son códigos semánticos:

- NACIONAL: provincia JN, municipio SD (46.165 filas).
- PROVINCIAL: provincia informada, municipio SN (308.955).
- MUNICIPAL: provincia y municipio informados (225.114).
- C.A.B.A: provincia C.A.B.A, municipio SD (9.675); categoría real no mencionada entre las tres clásicas del catálogo.
- SUBTE: triple campo vacío (2.492). En CUR se representa con NULL semántico y se conserva el significado documentado.

No se detectaron incumplimientos para los cinco casos. Es válido convertir los blancos de subte a NULL en CUR; no completar con una provincia o municipio inventados.

## 4. Claves candidatas y hallazgo principal

Pruebas ejecutadas tras normalizar los atributos de texto, dentro del mismo lote:

| Clave candidata | Grupos duplicados | Filas excedentes | Filas afectadas |
|---|---:|---:|---:|
| fecha + línea | 29.501 | 59.302 | 88.803 |
| fecha + empresa + línea | 42 | 42 | 84 |
| fecha + empresa + línea + tipo | 42 | 42 | 84 |
| fecha + empresa + línea + jurisdicción | 0 | 0 | 0 |
| fecha + empresa + línea + provincia | 31 | 31 | 62 |
| fecha + empresa + línea + municipio | 11 | 11 | 22 |
| fecha + empresa + línea + tipo + jurisdicción + provincia + municipio + AMBA | 0 | 0 | 0 |

Duplicados exactos de los diez campos del origen: 0. Agregar jurisdicción a la clave de fecha, empresa y línea alcanza unicidad **en esta copia**. No confundir unicidad observada con identidad empresarial garantizada. Proponer clave de servicio más robusta con los siete atributos descriptivos; representación canónica inequívoca de nulos, y hash estable (SHA-256 de la composición canónica). En REF/CON: `(fecha_transporte, id_servicio)`. No incluir cantidad, dato_preliminar, fecha_proceso ni id_lote en la clave de negocio.

No existe un ID oficial de empresa o servicio en este archivo; un cambio de descripción o geografía puede cambiar la clave derivada. Por ello documentar y revisar equivalencias antes de tratarlo como identidad persistente entre versiones.

### 42 colisiones potencialmente asociadas a revisiones de jurisdicción

Las 42 combinaciones fecha+empresa+línea corresponden a seis servicios y 84 filas. **Cada par contiene un registro preliminar y otro definitivo, con distinta jurisdicción:**

| Empresa | Línea | Jurisdicciones | Días |
|---|---|---|---:|
| COLECTIVEROS UNIDOS S.A. | CABA_LINEA_99 | C.A.B.A (SI) / NACIONAL (NO) | 11 |
| COMPAÑIA MICROOMNIBUS LA COLORADA SACI | LINEA_BSAS_506 | MUNICIPAL (NO) / PROVINCIAL (SI) | 7 |
| COMPAÑIA MICROOMNIBUS LA COLORADA SACI | LINEA_BSAS_503 | MUNICIPAL (NO) / PROVINCIAL (SI) | 6 |
| COMPAÑIA MICROOMNIBUS LA COLORADA SACI | LINEA_BSAS_508 | MUNICIPAL (NO) / PROVINCIAL (SI) | 6 |
| MICRO OMNIBUS PRIMERA JUNTA S.A | LINEA_BSAS_500 | MUNICIPAL (NO) / PROVINCIAL (SI) | 6 |
| MICRO OMNIBUS PRIMERA JUNTA S.A | LINEA_BSAS_509 | MUNICIPAL (NO) / PROVINCIAL (SI) | 6 |

Ejemplo: 01/02/2026, CABA_LINEA_99, C.A.B.A/JN: 3.074 usos preliminares frente a 3.119 definitivos en jurisdicción nacional. En las 42 pares, los preliminares suman 304.516 y los definitivos 317.580. Son valores observados, no una autorización para restar los preliminares del total: la diferencia de jurisdicción podría ser una rectificación, pero el archivo no trae un identificador de transacción que confirme esa equivalencia.

**Decisión pendiente:** retener los dos registros y marcar grupos para revisión; no usar DISTINCT ni eliminar preventivamente. Acordar qué hacer cuando coexista un dato definitivo y uno preliminar de distinta jurisdicción. Exponer por separado usos totales y usos preliminares, y evitar un KPI definitivo ambiguo hasta resolver las colisiones.

## 5. Datos preliminares e incrementalidad

37.434 filas preliminares: 37.182 en diciembre y 252 en meses previos (11 febrero, 31 marzo, 120 mayo, 4 junio, 71 septiembre y 15 octubre). Las revisiones pueden afectar particiones históricas. Controlar todos los días del nuevo snapshot y comparar hashes por clave; no cargar únicamente `MAX(fecha_transporte)`.

## 6. Recomendación para 2CUR (sin ejecutar todavía)

- La estructura presente es íntegra: no hay filas faltantes respecto a PRELANDING ni formatos inválidos medidos. Hay problemas de normalización y posibles conflictos de negocio que merecen tratamiento.
- Tipar fecha, cantidad, indicadores y metadatos; normalizar texto y convertir blancos geográficos semánticos a NULL, manteniendo RAW y los códigos JN/SD/SN.
- Comprobar unicidad por la clave completa tras el tipado y mantener un indicador de revisión en las 42 colisiones descritas. No eliminar datos como parte del perfilado.
- Conciliar la capa CUR en filas y suma contra RAW, registrando diferencias justificadas y rechazos. Publicar CON/DM solo después de resolver reglas relevantes.
- Cuidar el presupuesto de 1 GB: la tabla RAW actual ocupa 146 MB, revisar tamaño de CUR, REF e índices antes de ampliar a otros años.

**Estado:** perfilado completado; no creé ni cargué CUR. Próximo paso: confirmar tratamiento de colisiones y proponer su DDL con comentarios de todos los campos.
