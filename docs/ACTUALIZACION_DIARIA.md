# Actualización diaria SUBE (DESA)

**Estado 25/12/2026:** primera actualización real completada, tablero con datos al 23/12 y fecha de ingesta 25/12. El proceso manual incremental y el replay idempotente están verificados.
Desde el servidor cloud ambos CSV devuelven HTTP 503; la prueba desde GitHub Actions
confirmó certificado HTTPS vencido en el servidor oficial. No se desactiva TLS.

## Ventana móvil
- Fecha de corte de negocio: última fecha común disponible en ambos CSV menos un año
  calendario, más un día (inclusive). No se usa fecha de carga como fecha de transporte.
- RAW conserva texto original y ordinal del lote vigente por día. PRELANDING conserva
  el original verificado por SHA. CUR y REF solo reprocesan fechas nuevas o con huella
  distinta; borrar un día y reinsertar su foto ocurre en la misma transacción.
- Si desaparece una fecha vigente o una clave de negocio, abortar y revisar; no inferir bajas.
- El calendario debe cubrir las fechas nuevas. Antes del cambio de año ampliar dimensión
  con el JSON oficial validado. En enero usar ambos CSV anuales que intersecten la
  ventana: conservar los del año anterior; no esperar que el archivo nuevo incluya el año anterior.
- DM recalcula días y meses afectados, incluidos vencidos. Se mantiene el tablero existente.
- Control conservador: 900 MiB de margen en PostgreSQL, proyección de 2 KiB por fila
  reprocesada. Si rebasa el margen o el delta excede 100.000 registros, no publicar.
  Vigilar también 5 GiB de almacenamiento de archivos y 5 GiB egress; comprimir copias
  originales de nuevas versiones y no conservar indefinidamente aquellas ya sin linaje activo.
  No se purgan objetos automáticamente hasta validar el inventario y la trazabilidad.

## Ejecución manual
1. Descargar los dos CSV oficiales, guardar y verificar tamaño y SHA-256 contra PRELANDING.
2. Comparar huellas diarias de origen y RAW con `scripts/planificar_actualizacion.py`.
   La prueba sobre los 676.521 registros originales produjo cero días distintos.
3. Preparar los manifiestos verificados, luego generar una transacción incremental con
   `scripts/carga_incremental.py` (recibe archivos, JSON de huellas del destino y
   manifiestos). La transacción vuelve a comprobar las huellas para evitar carreras.
4. Ejecutar exclusivamente en DESA SUBE tras revisar el plan. No ejecutar contra PROD.
5. Verificar conteos, fechas, sumas, tamaño y tablero. Un replay del mismo contenido
   solo escribe la bitácora de ejecución; no toca ninguna capa de datos.

La prueba CI utiliza una base PostgreSQL 17 desechable y datos ficticios, no el ambiente Neon.
La ejecución real de una nueva versión requiere los dos archivos oficiales, no datos simulados.

### Ejecución via conector en DESA
El generador acepta `--sentencias-json` para devolver sentencias separadas que
deben enviarse juntas en una única transacción PostgreSQL. El conector Neon
permite ejecutar esa transacción en DESA (comprobado con tabla temporal, sin
cambios permanentes). No utilizar sentencias una por una ni incluir credenciales
en archivos. La copia de origen se prepara con `scripts/prelanding_version.py`;
gzip permite recuperar byte a byte el CSV y verificar el SHA original.
Medición sobre los archivos originales: usos 69,5 MB → 7,40 MB y tarjetas
4,25 MB → 0,43 MB. A ese ritmo, 365 pares de versiones comprimidas consumirían
aproximadamente 2,86 GB; controlar capacidad efectiva y versionado del servidor.


## Bitácoras de datos y de ejecución

La migración `sql/014_ctl_bitacoras.sql` crea en DESA dos tablas de control y una
vista de análisis. Cada campo está comentado para poder consultarlo desde DBeaver.

- `ctl.sube_bitacora_ejecuciones`: un intento por UUID, hora y estado, fuentes y
  hashes, volumen comparado y delta, duración perfil/SQL/total, CPU y RSS del
  proceso local si disponibles, tamaño PostgreSQL antes/después, tamaño de
  PRELANDING cuando se mide, filas físicas insertadas/actualizadas/eliminadas,
  etapa, SQLSTATE o error TLS y detalle saneado. Métricas ausentes son NULL,
  no cero. Las CU-horas de Neon y el egress mensual son cuotas del proyecto y
  no CPU ni transferencia atribuible directamente a una carga.
- `ctl.sube_bitacora_cambios_diarios`: por fuente y fecha de transporte, altas,
  modificaciones de hash REF, registros sin cambio, vencimientos y antigüedad
  respecto a la última fecha común. Diferencia cambios lógicos de reescrituras de
  un día. Las bajas inesperadas de fuente abortan y se registran como fallo.
- `ctl.vw_sube_patron_correcciones`: rangos 0–7, 8–30, 31–90, 91–180 y >180 días;
  excluye días nuevos normales y expiraciones. Conserva altas tardías.

### Protocolo de ejecución y fallos

Generar el SQL con `--auditoria-json auditoria.json --sentencias-json sentencias.json`.
Ejecutar `inicio_sql` del JSON en una transacción separada; luego todas las sentencias
del segundo JSON juntas. El cierre OK y el detalle de cambios se confirman con los
datos. Si hubo rollback, ejecutar el cierre ERROR fuera de la transacción, con código
y diagnóstico saneado. Si falla perfilado o descarga antes de generar SQL, crear una
fila independiente con UUID, tipo CARGA o DESCARGA, fase, fecha y error; no registrar
modificaciones ficticias. Una ejecución INICIADA que quede interrumpida requiere
revisar si hubo commit antes de cerrarla; no declarar éxito por defecto.

### Cómo decidir la ventana óptima

Conservar la comparación anual al inicio. Comparar de manera separada por fuente y
revisión real de publicación. Observar al menos 60 días de comparación con archivos
válidos y suficientes versiones distintas; los replays y errores no prueban que
no haya correcciones. Si no aparecen correcciones o altas históricas de >180 días,
proponer una ventana diaria de seis meses más un colchón y una reconciliación
anual semanal (sin reducir la retención consultable de un año). Si esa revisión
detecta cambios más antiguos, informar y volver a ampliar la ventana. No cambiar
automáticamente el alcance basándose solo en un puñado de días sin novedades.

Consultas de seguimiento:
```sql
SELECT fecha_proceso, tipo_ejecucion, estado, filas_origen, filas_raw_evaluadas,
       filas_delta, filas_vencidas, duracion_perfil_ms, duracion_sql_ms,
       duracion_total_ms, cpu_perfil_ms, rss_pico_kib,
       bytes_pg_antes, bytes_pg_despues, bytes_prelanding_despues,
       inserciones_bd, actualizaciones_bd, eliminaciones_bd,
       etapa_error, codigo_error, detalle_error
FROM ctl.sube_bitacora_ejecuciones
ORDER BY ts_inicio DESC;

SELECT fuente, rango_antiguedad, dias_fuente_con_novedades, modificaciones,
       altas_historicas, antiguedad_maxima
FROM ctl.vw_sube_patron_correcciones
ORDER BY fuente, rango_antiguedad;
```

## Evidencia de la primera actualización real — 25/12/2026

Los CSV remitidos por Guillermo se conservaron por SHA-256 en PRELANDING (gzip reversible, PUT y GET verificados), sin desactivar TLS ni modificar producción. La fuente oficial sigue fallando para la descarga programada. Comparé todas las huellas por fecha en DESA y ejecuté el generador versionado de carga incremental, sin cambios en el código.

| Fuente | Filas anteriores | Filas CSV nuevas | Altas del 23/12 | Días históricos modificados | Vencimientos |
|---|---:|---:|---:|---:|---:|
| Usos | 592.401 | 594.056 | 1.655 | 0 | 0 |
| Tarjetas | 84.120 | 84.350 | 230 | 0 | 0 |

Cobertura común: 01/01/2026–23/12/2026 (357 fechas). Conteos RAW, CUR, REF y CON iguales por fuente; suma de usos 3.458.099.722 y suma de cantidad de tarjetas segmentadas 2.959.747.301 conciliadas con DM (no representan personas únicas). KPI del tablero público verificado: usos 3.458.099.722, 357 días, última ingesta 25/12/2026. Se conservó el alcance anual.

Bitácora de carga `9e66e3b6-6523-4a0b-a784-b1d388b19a54`: estado OK; 678.406 filas de origen, 676.521 comparadas en RAW, 1.885 deltas, 0 vencidas; perfilado 3.360 ms, CPU local 3.359 ms, RSS pico 83.712 KiB, SQL 39.252 ms, tiempo de bitácora 48.233 ms; base de 648.495.104 a 651.091.968 bytes; objetos PRELANDING de 73.797.714 a 81.651.419 bytes. El refresco de agregados genera reescrituras físicas que no son modificaciones lógicas de hechos. Las dos filas de control de cambios registran exclusivamente las altas del 23/12.

Reejecuté los mismos archivos: `0d3263c6-e8ea-4db4-b6aa-45e2c637726a`, estado SIN_CAMBIOS, 0 filas delta, 0 inserciones, actualizaciones o eliminaciones en capas. Primer día de evidencia para estudiar correcciones; no reducir aún la ventana anual.
