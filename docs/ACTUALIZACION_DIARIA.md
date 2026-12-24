# Actualización diaria SUBE (DESA)

**Estado 24/12/2026:** el tablero continúa mostrando el último lote conciliado (22/12).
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
   no genera ninguna escritura.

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
