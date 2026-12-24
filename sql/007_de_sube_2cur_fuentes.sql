-- DESA | DDL capa curada de nuevas fuentes
BEGIN;

CREATE TABLE IF NOT EXISTS de_sube_2cur.transporte_sube_tarjetas (
 fecha_transporte DATE NOT NULL, amba BOOLEAN NOT NULL,motivo_atsf VARCHAR(64),genero VARCHAR(1),
 tipo_transporte VARCHAR(16) NOT NULL CHECK(tipo_transporte IN ('COLECTIVO','LANCHAS','TREN','SUBTE','TOTAL')),
 cant_trj BIGINT NOT NULL CHECK(cant_trj>=0),dato_preliminar BOOLEAN NOT NULL,
 fecha_proceso VARCHAR(8) NOT NULL CHECK(fecha_proceso ~ '^[0-9]{8}$'),id_lote UUID NOT NULL,nro_fila BIGINT NOT NULL CHECK(nro_fila>0),
 es_total BOOLEAN NOT NULL CHECK(es_total=(tipo_transporte='TOTAL')),
 flag_total_supera_modos BOOLEAN NOT NULL,flag_modos_incompletos BOOLEAN NOT NULL,
 flag_genero_no_documentado BOOLEAN NOT NULL,PRIMARY KEY(id_lote,nro_fila)
);

COMMENT ON TABLE de_sube_2cur.transporte_sube_tarjetas IS 'Tarjetas SUBE tipificadas por fecha, AMBA, motivo ATSF, género y modo, preserva TOTAL y flags de calidad; una fila por origen/lote.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_tarjetas.fecha_transporte IS 'Día de transporte del CSV, convertido a DATE.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_tarjetas.amba IS 'Indicador AMBA tipificado: SI→TRUE, NO→FALSE.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_tarjetas.motivo_atsf IS 'Motivo del Atributo Social Federal normalizado en NFC y mayúsculas; blanco→NULL sin inferir beneficio.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_tarjetas.genero IS 'Categoría del origen F/M/X; blanco→NULL, X conservado aunque no figure en diccionario.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_tarjetas.tipo_transporte IS 'Modo normalizado; LANCHA se homologa a LANCHAS de usos; TOTAL se conserva como nivel agregado.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_tarjetas.cant_trj IS 'Tarjetas únicas reportadas por fecha, segmento y modo; BIGINT no negativo; no equivale a personas ni se suma TOTAL con modos.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_tarjetas.dato_preliminar IS 'Indicador de origen SI/NO convertido a BOOLEAN.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_tarjetas.fecha_proceso IS 'Fecha de ingesta del lote YYYYMMDD.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_tarjetas.id_lote IS 'UUID del lote RAW y manifiesto, parte de PK física.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_tarjetas.nro_fila IS 'Ordinal del registro RAW, BIGINT y parte de PK física.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_tarjetas.es_total IS 'TRUE cuando el registro contiene categoría TOTAL publicada, no sumar junto con modos.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_tarjetas.flag_total_supera_modos IS 'TRUE en todas las filas del grupo fecha+AMBA+motivo+género con cinco modos y TOTAL superior a suma de cuatro medios; revisión metodológica.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_tarjetas.flag_modos_incompletos IS 'TRUE si falta o se repite alguno de cinco niveles esperados en el grupo, no descarta filas.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_tarjetas.flag_genero_no_documentado IS 'TRUE si género informado no nulo no está enumerado como F o M por el diccionario del recurso.';

CREATE TABLE IF NOT EXISTS de_sube_2cur.calendario_feriados (
 fecha_evento DATE NOT NULL,nombre_evento VARCHAR(256) NOT NULL,descripcion_evento VARCHAR(128),
 tipo_evento VARCHAR(16) NOT NULL CHECK(tipo_evento IN ('INAMOVIBLE','TRASLADABLE','NO_LABORABLE','TURISTICO','ESPECIAL')),
 ubicacion_nombre VARCHAR(64) NOT NULL,ubicacion_tipo VARCHAR(32) NOT NULL,fecha_actualizacion_fuente TIMESTAMPTZ NOT NULL,
 anio_fuente SMALLINT NOT NULL,json_evento JSONB NOT NULL,fecha_proceso VARCHAR(8) NOT NULL CHECK(fecha_proceso ~ '^[0-9]{8}$'),
 id_lote UUID NOT NULL,nro_fila BIGINT NOT NULL CHECK(nro_fila>0),
 alcance VARCHAR(16) NOT NULL CHECK(alcance IN ('NACIONAL','GENERAL','ESPECIFICO','LOCAL','REVISAR')),
 jurisdicciones_aplica TEXT[],flag_fuera_anio BOOLEAN NOT NULL,
 PRIMARY KEY(id_lote,nro_fila),CHECK((alcance='LOCAL')=(jurisdicciones_aplica IS NOT NULL))
);

COMMENT ON TABLE de_sube_2cur.calendario_feriados IS 'Eventos individuales de calendario tipificados; alcance jurídico y jurisdicciones locales explícitos. No es aún una dimensión de una fila por fecha.';

COMMENT ON COLUMN de_sube_2cur.calendario_feriados.fecha_evento IS 'Fecha startDate de evento oficial, convertida a DATE.';

COMMENT ON COLUMN de_sube_2cur.calendario_feriados.nombre_evento IS 'Nombre original, normalizado NFC y espacios, conserva mayúsculas/minúsculas.';

COMMENT ON COLUMN de_sube_2cur.calendario_feriados.descripcion_evento IS 'Descripción original; propiedad ausente/vacía pasa a NULL; json_evento conserva el original.';

COMMENT ON COLUMN de_sube_2cur.calendario_feriados.tipo_evento IS 'Tipo oficial normalizado a mayúsculas: INAMOVIBLE, TRASLADABLE, TURISTICO, NO_LABORABLE, ESPECIAL.';

COMMENT ON COLUMN de_sube_2cur.calendario_feriados.ubicacion_nombre IS 'Nombre de location original; no inferir alcance nacional desde este valor.';

COMMENT ON COLUMN de_sube_2cur.calendario_feriados.ubicacion_tipo IS 'Tipo original de location.';

COMMENT ON COLUMN de_sube_2cur.calendario_feriados.fecha_actualizacion_fuente IS 'dateModified del documento oficial, TIMESTAMPTZ; no fecha de ingesta.';

COMMENT ON COLUMN de_sube_2cur.calendario_feriados.anio_fuente IS 'Año nominal temporalCoverage del documento, SMALLINT.';

COMMENT ON COLUMN de_sube_2cur.calendario_feriados.json_evento IS 'Elemento original como JSONB consultable; archivo exacto preservado en PRELANDING.';

COMMENT ON COLUMN de_sube_2cur.calendario_feriados.fecha_proceso IS 'Fecha local de primera ingesta YYYYMMDD.';

COMMENT ON COLUMN de_sube_2cur.calendario_feriados.id_lote IS 'UUID del lote RAW de calendario y manifiesto, parte de PK.';

COMMENT ON COLUMN de_sube_2cur.calendario_feriados.nro_fila IS 'Posición de evento en JSON, BIGINT parte de PK.';

COMMENT ON COLUMN de_sube_2cur.calendario_feriados.alcance IS 'NACIONAL para feriados y turísticos; GENERAL para Jueves Santo; ESPECIFICO para días no laborables con notas a/b/c; LOCAL para casos validados por DNU 1103/2026; REVISAR otros.';

COMMENT ON COLUMN de_sube_2cur.calendario_feriados.jurisdicciones_aplica IS 'Arreglo de jurisdicciones para eventos locales verificados; NULL para otros alcances. No replicar como feriado general.';

COMMENT ON COLUMN de_sube_2cur.calendario_feriados.flag_fuera_anio IS 'TRUE cuando fecha del evento no pertenece al año nominal del documento. Preserva el siguiente 1 de enero.';

GRANT SELECT,INSERT ON de_sube_2cur.transporte_sube_tarjetas,de_sube_2cur.calendario_feriados TO sube_etl;

COMMIT;
