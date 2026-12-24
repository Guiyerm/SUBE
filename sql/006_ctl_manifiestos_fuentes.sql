-- DESA | manifiestos de copias exactas verificadas el 24/12/2026
BEGIN;

INSERT INTO ctl.control_archivos (id_lote,sha256,anio_origen,nombre_archivo,url_origen,fecha_proceso,tamano_bytes,cantidad_registros,fecha_transporte_desde,fecha_transporte_hasta,bucket,object_key,estado) VALUES ('cfdc4426-ecb6-436f-bcf9-531008b3d3fb','31cea894ace79d3f9d642e767f96b5ddaf87698866603cb9aaa961d6baabb81f',2026,'dat-ab-usuarios-2026.csv','https://archivos-datos.transporte.gob.ar/upload/Dat_Ab_Usuarios/dat-ab-usuarios-2026.csv','2026-12-24',4248322,84120,'2026-01-01','2026-12-22','sube-datalake','prelanding/sube/tarjetas/anio=2026/sha256=31cea894ace79d3f9d642e767f96b5ddaf87698866603cb9aaa961d6baabb81f/dat-ab-usuarios-2026.csv','VERIFICADO') ON CONFLICT (sha256) DO NOTHING RETURNING id_lote;

INSERT INTO ctl.control_archivos_calendario (id_lote,sha256,anio_fuente,nombre_archivo,url_origen,fecha_proceso,tamano_bytes,cantidad_registros,fecha_evento_desde,fecha_evento_hasta,bucket,object_key,estado) VALUES ('874311d7-ceeb-4d9e-8286-e648aad357e3','f5c394839f43407eb09b0a2400d4ab4cb9e0f3290a4353690cba0a54732e0062',2026,'holidays-2026-es.json','https://www.argentina.gob.ar/sites/default/files/holidays-2026-es.json','2026-12-24',21822,35,'2026-01-01','2027-01-01','sube-datalake','prelanding/calendario/anio=2026/sha256=f5c394839f43407eb09b0a2400d4ab4cb9e0f3290a4353690cba0a54732e0062/holidays-2026-es.json','VERIFICADO') ON CONFLICT (sha256) DO NOTHING RETURNING id_lote;

COMMIT;
