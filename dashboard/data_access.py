"""Acceso exclusivo al Data Mart, con consultas parametrizadas y caché."""
import os
import pandas as pd
import psycopg
from psycopg.rows import dict_row
import streamlit as st

SCHEMA = "de_sube_datamart"
QUERIES = {
    "cobertura": f"""
        WITH usos AS (
            SELECT min(fecha_transporte) desde, max(fecha_transporte) hasta,
                   max(fecha_proceso_max) fecha_proceso
            FROM {SCHEMA}.usos_diarios_modo_amba
        ), tarjetas AS (
            SELECT min(fecha_transporte) desde, max(fecha_transporte) hasta,
                   max(fecha_proceso_max) fecha_proceso
            FROM {SCHEMA}.tarjetas_diarias_modo_amba
        )
        SELECT LEAST(usos.desde, tarjetas.desde) desde,
               GREATEST(usos.hasta, tarjetas.hasta) hasta,
               usos.hasta hasta_usos, usos.fecha_proceso fecha_proceso_usos,
               tarjetas.hasta hasta_tarjetas, tarjetas.fecha_proceso fecha_proceso_tarjetas
        FROM usos CROSS JOIN tarjetas
    """,
    "usos": f"""
        SELECT fecha_transporte,tipo_transporte,amba,tipo_dia_general,
               flag_feriado_nacional,flag_turistico,flag_no_laborable_general,
               cantidad_usos,cantidad_usos_preliminares,cantidad_usos_revision,
               cantidad_registros,fecha_proceso_max
        FROM {SCHEMA}.usos_diarios_modo_amba
        WHERE fecha_transporte BETWEEN %(desde)s AND %(hasta)s
          AND tipo_transporte=ANY(%(modos)s) AND amba=ANY(%(regiones)s)
        ORDER BY fecha_transporte,tipo_transporte,amba
    """,
    "tarjetas": f"""
        SELECT fecha_transporte,tipo_transporte,amba,es_total,
               tarjetas_dia_segmentadas,tarjetas_dia_preliminares,
               cantidad_segmentos,segmentos_total_supera_modos,
               segmentos_modos_incompletos,segmentos_genero_no_documentado
        FROM {SCHEMA}.tarjetas_diarias_modo_amba
        WHERE fecha_transporte BETWEEN %(desde)s AND %(hasta)s
          AND (tipo_transporte=ANY(%(modos)s) OR es_total)
          AND amba=ANY(%(regiones)s)
        ORDER BY fecha_transporte,tipo_transporte,amba
    """,
    "cobertura_cruce": f"""
        SELECT fecha_transporte,tipo_transporte,amba,estado_cobertura,
               cantidad_usos,tarjetas_dia_segmentadas
        FROM {SCHEMA}.vw_demanda_vs_tarjetas_diaria
        WHERE fecha_transporte BETWEEN %(desde)s AND %(hasta)s
          AND tipo_transporte=ANY(%(modos)s) AND amba=ANY(%(regiones)s)
        ORDER BY fecha_transporte,tipo_transporte,amba
    """,
    "variacion": f"""
        SELECT fecha_transporte,tipo_transporte,amba,cantidad_usos,
               cantidad_usos_anterior,variacion_usos,variacion_pct
        FROM {SCHEMA}.vw_usos_variacion_diaria
        WHERE fecha_transporte BETWEEN %(desde)s AND %(hasta)s
          AND tipo_transporte=ANY(%(modos)s) AND amba=ANY(%(regiones)s)
        ORDER BY fecha_transporte,tipo_transporte,amba
    """,
    "ranking": f"""
        SELECT id_servicio,nombre_empresa,linea,tipo_transporte,amba,
               jurisdiccion,provincia_geografica,
               sum(cantidad_usos)::bigint cantidad_usos,
               sum(cantidad_usos_preliminares)::bigint cantidad_usos_preliminares,
               sum(cantidad_usos_revision)::bigint cantidad_usos_revision,
               sum(dias_con_datos)::integer dias_con_datos
        FROM {SCHEMA}.usos_mensuales_servicio
        WHERE mes_inicio=ANY(%(meses)s)
          AND tipo_transporte=ANY(%(modos)s) AND amba=ANY(%(regiones)s)
        GROUP BY id_servicio,nombre_empresa,linea,tipo_transporte,amba,
                 jurisdiccion,provincia_geografica
        ORDER BY cantidad_usos DESC,id_servicio
        LIMIT 50
    """,
    "territorio": f"""
        SELECT provincia_geografica,jurisdiccion,tipo_transporte,amba,
               sum(cantidad_usos)::bigint cantidad_usos,
               sum(cantidad_usos_preliminares)::bigint cantidad_usos_preliminares,
               sum(cantidad_usos_revision)::bigint cantidad_usos_revision
        FROM {SCHEMA}.usos_mensuales_jurisdiccion
        WHERE mes_inicio=ANY(%(meses)s)
          AND tipo_transporte=ANY(%(modos)s) AND amba=ANY(%(regiones)s)
        GROUP BY provincia_geografica,jurisdiccion,tipo_transporte,amba
        ORDER BY cantidad_usos DESC
    """,
}

def database_url():
    """No imprimir ni devolver la URL en mensajes de error."""
    value = os.environ.get("SUBE_DATABASE_URL")
    if not value:
        try:
            value = st.secrets["database"]["url"]
        except (KeyError, FileNotFoundError):
            raise RuntimeError("Conexión no configurada") from None
    if not value:
        raise RuntimeError("Conexión no configurada")
    # Validar usuario y SSL sin exponer contraseña ni hostname.
    cfg = psycopg.conninfo.conninfo_to_dict(value)
    if cfg.get("user") != "sube_dashboard" or cfg.get("sslmode") not in ("require", "verify-full", "verify-ca"):
        raise RuntimeError("Se requiere el rol lector sube_dashboard y SSL")
    return value

@st.cache_data(ttl=900, max_entries=96, show_spinner=False)
def query(name, params=None):
    """Solo consultas declaradas; nunca concatenar valores ingresados por visitantes."""
    with psycopg.connect(database_url(), connect_timeout=12, row_factory=dict_row) as conn:
        with conn.cursor() as cur:
            cur.execute("SET TRANSACTION READ ONLY")
            cur.execute("SET LOCAL statement_timeout = '15s'")
            cur.execute(QUERIES[name], params or {})
            names = [item.name for item in cur.description]
            rows = cur.fetchall()
    return pd.DataFrame(rows, columns=names)
