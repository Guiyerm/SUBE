# Fuentes adicionales del proyecto SUBE — 1RAW

Objetivo de negocio: comprender variaciones de demanda y usos por tarjeta activa sin confundir operaciones, tarjetas y personas.

## 1. PRELANDING: copias oficiales verificadas

| Fuente | Archivo | Fecha de negocio | Filas | Bytes |
|---|---|---|---:|---:|
| [Tarjetas SUBE 2026](https://datos.transporte.gob.ar/dataset/7ecd466b-5c6d-443a-9b99-f245f9d9c654/archivo/bbbc243f-ca39-4852-9168-dc656813f552) | dat-ab-usuarios-2026.csv | 2026-01-01 a 2026-12-22 | 84.120 | 4.248.322 |
| [Calendario oficial](https://www.argentina.gob.ar/sites/default/files/holidays-2026-es.json) | holidays-2026-es.json | 2026-01-01 a 2027-01-01 | 35 eventos | 21.822 |

Tarjetas: el archivo fue descargado por Guillermo desde la [URL CSV oficial](https://archivos-datos.transporte.gob.ar/upload/Dat_Ab_Usuarios/dat-ab-usuarios-2026.csv) debido a HTTP 503 desde el entorno cloud. Calendario: la página [Feriados](https://www.argentina.gob.ar/feriados) expone su recurso JSON en configuración pública. El documento declara modificación 2026-10-02T12:42:31Z. Ambos originales se recuperaron del bucket privado y verificaron sus SHA-256 exactos.

- Tarjetas SHA-256: `31cea894ace79d3f9d642e767f96b5ddaf87698866603cb9aaa961d6baabb81f`. Lote `cfdc4426-ecb6-436f-bcf9-531008b3d3fb`.
- Calendario SHA-256: `f5c394839f43407eb09b0a2400d4ab4cb9e0f3290a4353690cba0a54732e0062`. Lote `874311d7-ceeb-4d9e-8286-e648aad357e3`.

No versionar las copias de datos en Git. El manifiesto `ctl.control_archivos` registra ambas fuentes CSV de SUBE; el calendario tiene `ctl.control_archivos_calendario` porque su recurso de año nominal 2026 contiene un evento de enero 2027, que no corresponde al control anual de fechas de transporte.

## 2. Tarjetas SUBE: perfilado RAW

`de_sube_1raw.transporte_sube_tarjetas`. Todos los campos TEXT NOT NULL, PK técnica (id_lote,nro_fila). Los vacíos originales no son NULL. Una fila por fecha, región, motivo ATSF, género y medio, incluida la categoría TOTAL.

| Campo de origen | Máximo caracteres | Vacíos | Tipo CUR propuesto |
|---|---:|---:|---|
| dia_transporte | 10 | 0 | DATE, fecha_transporte |
| amba | 2 | 0 | BOOLEAN |
| motivo_atsf | 30 | 14.240 | VARCHAR(64), NULL blancas |
| genero | 1 | 3.560 | VARCHAR(1), NULL blancos |
| tipo_transporte | 9 | 0 | VARCHAR(16), normalizar LANCHA→LANCHAS, conservar TOTAL |
| cant_trj | 7 | 0 | BIGINT |
| dato_preliminar | 2 | 0 | BOOLEAN |
| fecha_proceso | 8 | 0 | VARCHAR(8) |
| id_lote | 36 | 0 | UUID |
| nro_fila | 9 | 0 | BIGINT |

- 84.120 filas y 84.120 claves candidatas distintas; 356 días consecutivos, misma cobertura que usos de SUBE. 0 duplicados exactos o de clave; 0 cantidades inválidas, mínimo 0, máximo 1.137.526, 26.667 ceros. 5.510 filas preliminares.
- 23.600 filas con género X (dominio de origen no descrito por el diccionario que enumera F/M/vacío). Preservar X y marcar divergencia de documentación, no imputar género. El vacío de género refiere a tarjetas no registradas según catálogo; no inferir que el vacío de motivo ATSF equivale necesariamente a "sin beneficio".
- Motivos informados: PENSION, JUBILACION, OTRO, AUH, MONOTRIBUTO SOCIAL, PROGRESAR, PERSONAL DEL TRABAJO DOMÉSTICO y blanco.
- La clave de negocio candidata en REF será fecha_transporte + amba + motivo_atsf + genero + tipo_transporte (nulos representados explícitamente). Cantidad y preliminar no son identificadores.

### Controles de no aditividad

16.824 grupos fecha+AMBA+motivo+género. Cada uno contiene los cinco modos y mantiene coherencia del indicador preliminar:

| Control | Grupos |
|---|---:|
| TOTAL igual a suma de cuatro medios | 3.594 |
| TOTAL menor que la suma de medios | 7.384 |
| TOTAL mayor que la suma de medios | 5.846 |
| TOTAL menor al máximo individual | 0 |

La primera diferencia puede originarse por tarjetas que usaron más de un medio. El segundo sentido (TOTAL supera suma de modos) merece revisión porque bajo una cobertura idéntica no es esperable. Ejemplo: 19/12/2026, interior, AUH, F, TOTAL 58.685 vs suma de medios 58.117 (568 de diferencia). El exceso positivo acumulado entre grupos es 464.191 tarjetas-día segmentadas, no personas distintas. No sustituir TOTAL por la suma de modos ni tratar como error confirmado sin consultar metodología. Conservar y marcar todos los grupos afectados.

No sumar TOTAL con los medios; ni sumar tarjetas-día a través de días y llamar al resultado usuarios únicos mensuales. Los segmentos de motivo/género deben demostrar aditividad antes de agregarlos. Para usos/tarjeta, agregar ambos hechos al nivel compatible fecha, AMBA y modo, nunca unir tarjetas con cada línea/empresa. Para TOTAL regional usar usos agregados y el TOTAL de tarjetas publicado, sujeto a controles de cobertura y consistencia de segmentos.

## 3. Feriados: perfilado RAW

`de_sube_1raw.calendario_feriados`: 12 columnas TEXT NOT NULL, PK física (id_lote,nro_fila). Nueve columnas derivadas de los campos del JSON oficial, tres técnicas. `json_evento` conserva el elemento completo (incluye posición y propiedades), PRELANDING conserva el documento exacto.

35 eventos, 32 fechas distintas. 34 eventos en 2026, 1 el 01/01/2027. 17 feriados nacionales (inamovibles o trasladables) en 2026; 3 días turísticos y 2 eventos locales. Dos eventos locales no traen description, se guardan vacíos en la columna y se conserva la ausencia en el JSON. No filtrar 2027 en RAW.

Los feriados locales del 10/11 (Córdoba, CABA) y 11/11 (Buenos Aires) se confirman en [DNU 1103/2026](https://www.argentina.gob.ar/normativa/nacional/norma-430580/texto), aunque la propiedad location.name del JSON diga Argentina. No expandirlos a todo el país. Los días no laborables religiosos específicos tampoco equivalen a feriado nacional. El [Decreto 1512/2026](https://www.argentina.gob.ar/normativa/nacional/norma-433571/texto) declara asueto de la administración nacional el 24/12 y 31/12; no son feriados generales y no figuran en esta copia JSON. Enriquecimiento futuro: registrarlos por separado con su fuente y alcance, no sobreescribir el origen.

CUR deberá tipificar fecha, año, fecha de actualización y categoría, conservar eventos múltiples en una misma fecha, y diferenciar feriado nacional, día no laborable general/turístico/específico y alcance local. REF/CON podrá construir una dimensión de calendario diaria, agregando los eventos de forma controlada, y una relación de feriados por provincia; no unir directamente todos los eventos al hecho porque duplicaría las transacciones.

## 4. Evidencia de carga y reproducibilidad — 24/12/2026

- PRELANDING verificado mediante descarga y SHA-256 de ambos originales.
- RAW tarjetas: 84.120 insertadas, conciliación byte semántico de campos mediante MD5 ordenado `38756979ade00f260412ff5637aa83ad`; replay 0.
- RAW calendario: 35 insertadas, MD5 ordenado `3578b8a1fbfe73e1cb72caa2c4a8e869`; replay 0.
- Comentarios: 10/10 tarjetas, 12/12 calendario, 14/14 control de calendario. Tablas documentadas.
- Base DESA: 332 MB, incluye RAW/CUR usos y nuevas fuentes RAW. Producción sin modificaciones.

1. Ejecutar [DDL](../sql/005_de_sube_1raw_fuentes.sql) como propietario.
2. Registrar originales ya verificados con [manifiestos del lote](../sql/006_ctl_manifiestos_fuentes.sql). No ejecutar para una versión diferente sin ajustar datos verificados.
3. [Cargador HTTP](../scripts/raw_fuentes.mjs) utiliza el driver oficial para Neon, verifica SHA/bytes/conteo del manifiesto antes de insertar, conserva TEXT y compara hash ordenado al finalizar. Usa SUBE_ENV=development y SUBE_DATABASE_URL del rol sube_etl, sin secretos en repo; instalar Node y dependencias del [package.json](../package.json). Ejemplo: `node scripts/raw_fuentes.mjs tarjetas <archivo_recuperado> cfdc4426-ecb6-436f-bcf9-531008b3d3fb`.
4. Ejecutar [SELECT de perfilado](../sql/validaciones/03_perfilado_fuentes_1raw.sql). La próxima etapa es 2CUR para tarjetas y calendario, y recién después los hechos/dimensiones de 3REF y 4CON.

