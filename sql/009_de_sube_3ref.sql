-- DESA | DDL 3REF. Ejecutar como propietario, solo en rama desarrollo.
BEGIN;

CREATE SCHEMA IF NOT EXISTS de_sube_3ref;

COMMENT ON SCHEMA de_sube_3ref IS 'Capa refinada SUBE en desarrollo: dimensiones, hechos diarios separados y trazabilidad de primera versión validada.';

CREATE TABLE IF NOT EXISTS de_sube_3ref.dim_fecha (
  fecha DATE PRIMARY KEY,
  anio SMALLINT NOT NULL,
  mes SMALLINT NOT NULL CHECK(mes BETWEEN 1 AND 12),
  dia SMALLINT NOT NULL CHECK(dia BETWEEN 1 AND 31),
  dia_semana SMALLINT NOT NULL CHECK(dia_semana BETWEEN 1 AND 7),
  flag_fin_semana BOOLEAN NOT NULL,
  flag_feriado_nacional BOOLEAN NOT NULL,
  flag_turistico BOOLEAN NOT NULL,
  flag_no_laborable_general BOOLEAN NOT NULL,
  flag_evento_local BOOLEAN NOT NULL,
  flag_evento_especifico BOOLEAN NOT NULL,
  cantidad_eventos INTEGER NOT NULL CHECK(cantidad_eventos>=0),
  id_lote_calendario UUID NOT NULL REFERENCES ctl.control_archivos_calendario(id_lote)
);

COMMENT ON TABLE de_sube_3ref.dim_fecha IS 'Una fila por fecha de calendario 2026 y el primer día de 2027; feriados generales separados de eventos locales y específicos. No unir hechos directamente al calendario de eventos.';

COMMENT ON COLUMN de_sube_3ref.dim_fecha.fecha IS 'Día del calendario civil; clave de la dimensión.';

COMMENT ON COLUMN de_sube_3ref.dim_fecha.anio IS 'Año calendario.';

COMMENT ON COLUMN de_sube_3ref.dim_fecha.mes IS 'Mes calendario 1-12.';

COMMENT ON COLUMN de_sube_3ref.dim_fecha.dia IS 'Día del mes.';

COMMENT ON COLUMN de_sube_3ref.dim_fecha.dia_semana IS 'Día ISO de la semana, lunes=1.';

COMMENT ON COLUMN de_sube_3ref.dim_fecha.flag_fin_semana IS 'Sábado o domingo.';

COMMENT ON COLUMN de_sube_3ref.dim_fecha.flag_feriado_nacional IS 'Evento de alcance nacional de tipo INAMOVIBLE o TRASLADABLE; no incluye turismo.';

COMMENT ON COLUMN de_sube_3ref.dim_fecha.flag_turistico IS 'Día turístico nacional según calendario oficial.';

COMMENT ON COLUMN de_sube_3ref.dim_fecha.flag_no_laborable_general IS 'Día no laborable de alcance general, no confundir con feriado.';

COMMENT ON COLUMN de_sube_3ref.dim_fecha.flag_evento_local IS 'Existe evento local; no implica aplicación universal.';

COMMENT ON COLUMN de_sube_3ref.dim_fecha.flag_evento_especifico IS 'Existe no laborable específico; no aplicable a toda la población.';

COMMENT ON COLUMN de_sube_3ref.dim_fecha.cantidad_eventos IS 'Cantidad de eventos publicados para la fecha en el lote calendario.';

COMMENT ON COLUMN de_sube_3ref.dim_fecha.id_lote_calendario IS 'Lote oficial usado para construir indicadores; fecha sin evento también queda vinculada.';

CREATE TABLE IF NOT EXISTS de_sube_3ref.dim_servicio (
  id_servicio VARCHAR(64) PRIMARY KEY CHECK(id_servicio ~ '^[0-9a-f]{64}$'),
  nombre_empresa VARCHAR(128) NOT NULL,
  linea VARCHAR(64) NOT NULL,
  amba BOOLEAN NOT NULL,
  tipo_transporte VARCHAR(16) NOT NULL,
  jurisdiccion VARCHAR(16),
  provincia VARCHAR(32),
  municipio VARCHAR(64),
  fecha_primera_observacion DATE NOT NULL
);

COMMENT ON TABLE de_sube_3ref.dim_servicio IS 'Servicio identificado por los siete atributos normalizados de 2CUR; no constituye identificador oficial de operador ni línea.';

COMMENT ON COLUMN de_sube_3ref.dim_servicio.id_servicio IS 'SHA-256 de atributos canónicos; mismo ID que 2CUR.';

COMMENT ON COLUMN de_sube_3ref.dim_servicio.nombre_empresa IS 'Nombre normalizado de la empresa según 2CUR.';

COMMENT ON COLUMN de_sube_3ref.dim_servicio.linea IS 'Código de línea informado, conserva texto.';

COMMENT ON COLUMN de_sube_3ref.dim_servicio.amba IS 'Indicador AMBA del origen.';

COMMENT ON COLUMN de_sube_3ref.dim_servicio.tipo_transporte IS 'Modo homologado en 2CUR.';

COMMENT ON COLUMN de_sube_3ref.dim_servicio.jurisdiccion IS 'Jurisdicción informada, NULL cuando no consta.';

COMMENT ON COLUMN de_sube_3ref.dim_servicio.provincia IS 'Código informado, JN no representa provincia.';

COMMENT ON COLUMN de_sube_3ref.dim_servicio.municipio IS 'Código informado, SD/SN no equivalen a municipios.';

COMMENT ON COLUMN de_sube_3ref.dim_servicio.fecha_primera_observacion IS 'Menor fecha de transporte observada para este identificador en lote semilla.';

CREATE TABLE IF NOT EXISTS de_sube_3ref.dim_segmento_tarjeta (
  id_segmento VARCHAR(64) PRIMARY KEY CHECK(id_segmento ~ '^[0-9a-f]{64}$'),
  amba BOOLEAN NOT NULL,
  motivo_atsf VARCHAR(64),
  genero VARCHAR(1),
  tipo_transporte VARCHAR(16) NOT NULL,
  es_total BOOLEAN NOT NULL CHECK(es_total=(tipo_transporte='TOTAL')),
  flag_genero_no_documentado BOOLEAN NOT NULL
);

COMMENT ON TABLE de_sube_3ref.dim_segmento_tarjeta IS 'Combinación estable de AMBA, motivo ATSF, género y modo. Conserva NULL y nivel TOTAL como dimensiones explícitas.';

COMMENT ON COLUMN de_sube_3ref.dim_segmento_tarjeta.id_segmento IS 'SHA-256 del arreglo JSONB canónico AMBA, motivo, género y modo; incluye NULL.';

COMMENT ON COLUMN de_sube_3ref.dim_segmento_tarjeta.amba IS 'Indicador AMBA del origen.';

COMMENT ON COLUMN de_sube_3ref.dim_segmento_tarjeta.motivo_atsf IS 'Motivo informado del atributo social federal, nulo desconocido.';

COMMENT ON COLUMN de_sube_3ref.dim_segmento_tarjeta.genero IS 'Categoría F/M/X o NULL; X conservado sin interpretar.';

COMMENT ON COLUMN de_sube_3ref.dim_segmento_tarjeta.tipo_transporte IS 'Modo homologado, incluye TOTAL como nivel separado.';

COMMENT ON COLUMN de_sube_3ref.dim_segmento_tarjeta.es_total IS 'Marca TOTAL publicado; no sumarlo junto con modos.';

COMMENT ON COLUMN de_sube_3ref.dim_segmento_tarjeta.flag_genero_no_documentado IS 'Género no nulo fuera de F/M enumerados en diccionario.';

CREATE TABLE IF NOT EXISTS de_sube_3ref.calendario_eventos (
  id_lote UUID NOT NULL REFERENCES ctl.control_archivos_calendario(id_lote),
  nro_fila BIGINT NOT NULL,
  fecha_evento DATE NOT NULL REFERENCES de_sube_3ref.dim_fecha(fecha),
  nombre_evento VARCHAR(256) NOT NULL,
  tipo_evento VARCHAR(16) NOT NULL,
  alcance VARCHAR(16) NOT NULL,
  jurisdicciones_aplica TEXT[],
  fecha_actualizacion_fuente TIMESTAMPTZ NOT NULL,
  fecha_proceso VARCHAR(8) NOT NULL,
  flag_fuera_anio BOOLEAN NOT NULL,
  PRIMARY KEY(id_lote,nro_fila)
);

COMMENT ON TABLE de_sube_3ref.calendario_eventos IS 'Eventos oficiales individuales de lote semilla, incluidas fechas repetidas; conservar por trazabilidad, no unir directamente a hechos.';

COMMENT ON COLUMN de_sube_3ref.calendario_eventos.id_lote IS 'Lote de calendario verificado.';

COMMENT ON COLUMN de_sube_3ref.calendario_eventos.nro_fila IS 'Ordinal del evento en JSON fuente.';

COMMENT ON COLUMN de_sube_3ref.calendario_eventos.fecha_evento IS 'Fecha de evento oficial.';

COMMENT ON COLUMN de_sube_3ref.calendario_eventos.nombre_evento IS 'Nombre normalizado en CUR.';

COMMENT ON COLUMN de_sube_3ref.calendario_eventos.tipo_evento IS 'Categoría oficial del evento.';

COMMENT ON COLUMN de_sube_3ref.calendario_eventos.alcance IS 'NACIONAL, GENERAL, ESPECIFICO, LOCAL o REVISAR según CUR.';

COMMENT ON COLUMN de_sube_3ref.calendario_eventos.jurisdicciones_aplica IS 'Jurisdicciones validadas para evento LOCAL; NULL en otros casos.';

COMMENT ON COLUMN de_sube_3ref.calendario_eventos.fecha_actualizacion_fuente IS 'Fecha de modificación publicada por la fuente.';

COMMENT ON COLUMN de_sube_3ref.calendario_eventos.fecha_proceso IS 'YYYYMMDD de ingesta; el JSON completo y descripción se consultan en CUR.';

COMMENT ON COLUMN de_sube_3ref.calendario_eventos.flag_fuera_anio IS 'Evento fuera del año nominal de publicación.';

CREATE TABLE IF NOT EXISTS de_sube_3ref.calendario_eventos_locales (
  id_lote UUID NOT NULL,
  nro_fila BIGINT NOT NULL,
  jurisdiccion_aplica TEXT NOT NULL,
  PRIMARY KEY(id_lote,nro_fila,jurisdiccion_aplica), FOREIGN KEY(id_lote,nro_fila) REFERENCES de_sube_3ref.calendario_eventos(id_lote,nro_fila)
);

COMMENT ON TABLE de_sube_3ref.calendario_eventos_locales IS 'Puente evento-jurisdicción para alcance local. Una fila por evento y jurisdicción, usar EXISTS o agregar por fecha y jurisdicción antes de unir.';

COMMENT ON COLUMN de_sube_3ref.calendario_eventos_locales.id_lote IS 'Lote de calendario cuyo evento se referencia.';

COMMENT ON COLUMN de_sube_3ref.calendario_eventos_locales.nro_fila IS 'Ordinal del evento fuente.';

COMMENT ON COLUMN de_sube_3ref.calendario_eventos_locales.jurisdiccion_aplica IS 'Jurisdicción afectada según la validación oficial de 2CUR.';

CREATE TABLE IF NOT EXISTS de_sube_3ref.fct_usos_diarios (
  fecha_transporte DATE NOT NULL REFERENCES de_sube_3ref.dim_fecha(fecha),
  id_servicio VARCHAR(64) NOT NULL REFERENCES de_sube_3ref.dim_servicio(id_servicio),
  cantidad BIGINT NOT NULL CHECK(cantidad>=0),
  dato_preliminar BOOLEAN NOT NULL,
  flag_revision BOOLEAN NOT NULL,
  motivo_revision VARCHAR(64),
  fecha_proceso VARCHAR(8) NOT NULL CHECK(fecha_proceso ~ '^[0-9]{8}$'),
  id_lote UUID NOT NULL REFERENCES ctl.control_archivos(id_lote),
  nro_fila BIGINT NOT NULL CHECK(nro_fila>0),
  hash_registro VARCHAR(64) NOT NULL CHECK(hash_registro ~ '^[0-9a-f]{64}$'),
  ts_actualizacion TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY(fecha_transporte,id_servicio), UNIQUE(id_lote,nro_fila), CHECK(flag_revision=(motivo_revision IS NOT NULL))
);

COMMENT ON TABLE de_sube_3ref.fct_usos_diarios IS 'Hecho diario por servicio; versión semilla íntegra, casos de jurisdicción en revisión conservados. PK de negocio fecha+servicio; RAW/CUR preservan todas las versiones.';

COMMENT ON COLUMN de_sube_3ref.fct_usos_diarios.fecha_transporte IS 'Fecha de negocio del uso según CUR.';

COMMENT ON COLUMN de_sube_3ref.fct_usos_diarios.id_servicio IS 'Identificador canónico del servicio, FK dimensión.';

COMMENT ON COLUMN de_sube_3ref.fct_usos_diarios.cantidad IS 'Cantidad de usos/transacciones netas, no pasajeros.';

COMMENT ON COLUMN de_sube_3ref.fct_usos_diarios.dato_preliminar IS 'Indicador preliminar publicado.';

COMMENT ON COLUMN de_sube_3ref.fct_usos_diarios.flag_revision IS 'Caso de potencial reclasificación de jurisdicción; no implica baja.';

COMMENT ON COLUMN de_sube_3ref.fct_usos_diarios.motivo_revision IS 'Motivo de revisión CUR o NULL.';

COMMENT ON COLUMN de_sube_3ref.fct_usos_diarios.fecha_proceso IS 'Fecha de ingesta de la versión fuente YYYYMMDD.';

COMMENT ON COLUMN de_sube_3ref.fct_usos_diarios.id_lote IS 'Lote de la versión observada; manifiesto y prelanding.';

COMMENT ON COLUMN de_sube_3ref.fct_usos_diarios.nro_fila IS 'Ordinal de fila CUR/RAW, junto a id_lote.';

COMMENT ON COLUMN de_sube_3ref.fct_usos_diarios.hash_registro IS 'SHA-256 canónico de cantidad, preliminar y flags/motivo; excluye metadatos de carga y PK.';

COMMENT ON COLUMN de_sube_3ref.fct_usos_diarios.ts_actualizacion IS 'Instante de inserción o modificación efectiva del hecho en REF.';

CREATE TABLE IF NOT EXISTS de_sube_3ref.fct_tarjetas_diarias (
  fecha_transporte DATE NOT NULL REFERENCES de_sube_3ref.dim_fecha(fecha),
  id_segmento VARCHAR(64) NOT NULL REFERENCES de_sube_3ref.dim_segmento_tarjeta(id_segmento),
  cant_trj BIGINT NOT NULL CHECK(cant_trj>=0),
  dato_preliminar BOOLEAN NOT NULL,
  flag_total_supera_modos BOOLEAN NOT NULL,
  flag_modos_incompletos BOOLEAN NOT NULL,
  fecha_proceso VARCHAR(8) NOT NULL CHECK(fecha_proceso ~ '^[0-9]{8}$'),
  id_lote UUID NOT NULL REFERENCES ctl.control_archivos(id_lote),
  nro_fila BIGINT NOT NULL CHECK(nro_fila>0),
  hash_registro VARCHAR(64) NOT NULL CHECK(hash_registro ~ '^[0-9a-f]{64}$'),
  ts_actualizacion TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY(fecha_transporte,id_segmento), UNIQUE(id_lote,nro_fila)
);

COMMENT ON TABLE de_sube_3ref.fct_tarjetas_diarias IS 'Hecho separado de tarjetas diarias por segmento AMBA/motivo/género/modo; el nivel TOTAL se mantiene separado de modos. No equivale a personas únicas.';

COMMENT ON COLUMN de_sube_3ref.fct_tarjetas_diarias.fecha_transporte IS 'Fecha de negocio del reporte.';

COMMENT ON COLUMN de_sube_3ref.fct_tarjetas_diarias.id_segmento IS 'FK de segmento canónico.';

COMMENT ON COLUMN de_sube_3ref.fct_tarjetas_diarias.cant_trj IS 'Tarjetas informadas por día y segmento; no pasajeros ni únicos anuales.';

COMMENT ON COLUMN de_sube_3ref.fct_tarjetas_diarias.dato_preliminar IS 'Indicador preliminar publicado.';

COMMENT ON COLUMN de_sube_3ref.fct_tarjetas_diarias.flag_total_supera_modos IS 'TOTAL publicado supera la suma de medios en grupo; revisar no corregir.';

COMMENT ON COLUMN de_sube_3ref.fct_tarjetas_diarias.flag_modos_incompletos IS 'Falta o duplicación de algún nivel del grupo.';

COMMENT ON COLUMN de_sube_3ref.fct_tarjetas_diarias.fecha_proceso IS 'Fecha de ingesta de versión YYYYMMDD.';

COMMENT ON COLUMN de_sube_3ref.fct_tarjetas_diarias.id_lote IS 'Lote fuente verificado.';

COMMENT ON COLUMN de_sube_3ref.fct_tarjetas_diarias.nro_fila IS 'Ordinal CUR/RAW para trazabilidad.';

COMMENT ON COLUMN de_sube_3ref.fct_tarjetas_diarias.hash_registro IS 'SHA-256 canónico de cantidad, preliminar y flags; excluye metadatos y PK.';

COMMENT ON COLUMN de_sube_3ref.fct_tarjetas_diarias.ts_actualizacion IS 'Instante de inserción o modificación efectiva en REF.';

GRANT USAGE ON SCHEMA de_sube_3ref TO sube_etl;

GRANT SELECT,INSERT ON ALL TABLES IN SCHEMA de_sube_3ref TO sube_etl;

COMMIT;
