"""Plan de actualización incremental SUBE. Sin escrituras ni secretos en logs."""
from __future__ import annotations
import argparse
import csv
import hashlib
import json
import re
from collections import defaultdict
from datetime import date, timedelta
from pathlib import Path

CAMPOS = {
    "usos": ("dia_transporte","nombre_empresa","linea","amba","tipo_transporte",
             "jurisdiccion","provincia","municipio","cantidad","dato_preliminar"),
    "tarjetas": ("dia_transporte","amba","motivo_atsf","genero","tipo_transporte","cant_trj","dato_preliminar"),
}
SEP = chr(31)


def hashes_csv(path, tipo, anio):
    """Huella por día, independiente del orden, sensible a duplicados y cambios."""
    campos = CAMPOS[tipo]
    grupos = defaultdict(list)
    with Path(path).open(encoding="utf-8-sig", newline="") as stream:
        reader = csv.reader(stream, strict=True)
        if tuple(c.strip().lower() for c in next(reader, [])) != campos:
            raise ValueError(f"Encabezado inválido: {tipo}")
        for i, row in enumerate(reader, 1):
            if len(row) != len(campos) or any(SEP in c or chr(0) in c for c in row):
                raise ValueError(f"Registro inválido en {tipo}: {i}")
            if not re.fullmatch(r"[0-9]{4}-[0-9]{2}-[0-9]{2}", row[0]):
                raise ValueError(f"Fecha inválida en {tipo}: {i}")
            fecha = date.fromisoformat(row[0])
            if fecha.year != anio:
                raise ValueError(f"Fecha de otro año en {tipo}: {i}")
            grupos[fecha].append(hashlib.sha256(SEP.join(row).encode()).hexdigest())
    if not grupos:
        raise ValueError(f"Archivo vacío: {tipo}")
    return {d: (len(h), hashlib.sha256("".join(sorted(h)).encode()).hexdigest())
            for d, h in grupos.items()}


def corte_anual(ultima):
    """Intervalo inclusivo de un año civil, anclado en la última fecha común."""
    try:
        anterior = ultima.replace(year=ultima.year - 1)
    except ValueError:
        anterior = ultima.replace(year=ultima.year - 1, day=28)
    return anterior + timedelta(days=1)


def plan(origen, actual):
    """Plan por tipo. No tratar una fecha ausente del archivo como baja."""
    if not all(origen[t] for t in CAMPOS):
        raise ValueError("Falta una fuente")
    ultimo = min(max(origen[t]) for t in CAMPOS)
    if any(actual[t] and max(actual[t]) > max(origen[t]) for t in CAMPOS):
        raise ValueError("Fuente retrocedió; no publicar ni purgar")
    corte = corte_anual(ultimo)
    resultado = {}
    for t in CAMPOS:
        nuevo, anterior = origen[t], actual[t]
        # Las dos fuentes se publican hasta la misma fecha disponible.
        faltan = sorted(d for d in anterior if corte <= d <= ultimo and d not in nuevo)
        if faltan:
            raise ValueError(f"{t}: desaparecieron {len(faltan)} días vigentes; revisar")
        # Sin agujeros respecto a la propia primera fecha cubierta del origen.
        primero = max(corte, min(nuevo))
        esperado = {primero + timedelta(days=i) for i in range((ultimo-primero).days+1)}
        if not esperado <= set(nuevo):
            raise ValueError(f"{t}: cobertura discontinua; revisar")
        cambios = sorted(d for d in nuevo if corte <= d <= ultimo and nuevo[d] != anterior.get(d))
        vencidos = sorted(d for d in anterior if d < corte)
        resultado[t] = {"dias_nuevos": [d for d in cambios if d not in anterior],
                        "dias_modificados": [d for d in cambios if d in anterior],
                        "dias_vencidos": vencidos,
                        "filas_a_procesar": sum(nuevo[d][0] for d in cambios),
                        "filas_a_vencer": sum(anterior[d][0] for d in vencidos)}
    return {"fecha_hasta": ultimo, "fecha_desde": corte, "fuentes": resultado}


def consulta_dias(tipo):
    campos = ",".join(CAMPOS[tipo])
    return f"""
    WITH filas AS (
      SELECT dia_transporte::date fecha,
             encode(sha256(convert_to(concat_ws(chr(31),{campos}),'UTF8')),'hex') huella
      FROM de_sube_1raw.transporte_sube_{tipo}
    )
    SELECT fecha,count(*)::bigint filas,
           encode(sha256(convert_to(string_agg(huella,'' ORDER BY huella COLLATE "C"),'UTF8')),'hex') huella
    FROM filas GROUP BY fecha
    ORDER BY fecha
    """


def leer_dias(con, tipo):
    return {d: (n, h) for d, n, h in con.execute(consulta_dias(tipo)).fetchall()}


def cli():
    import os
    import psycopg
    from psycopg.conninfo import conninfo_to_dict
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--usos", type=Path, nargs="+", required=True)
    ap.add_argument("--tarjetas", type=Path, nargs="+", required=True)
    args = ap.parse_args()
    origen = {}
    for t in CAMPOS:
        origen[t] = {}
        for p in getattr(args,t):
            m = re.fullmatch(r"dat-ab-(?:usos|usuarios)-(\d{4})\.csv",p.name)
            if not m:
                raise ValueError("Nombre de archivo anual inesperado")
            h = hashes_csv(p,t,int(m.group(1)))
            if origen[t].keys() & h.keys():
                raise ValueError("Dos archivos del mismo período")
            origen[t].update(h)
    dsn = os.environ["SUBE_DATABASE_URL"]
    info = conninfo_to_dict(dsn)
    if info.get("host") != "ep-snowy-pond-blajp29j.c-17.us-east-1.aws.neon.tech" or info.get("dbname") != "sube":
        raise ValueError("Este plan apunta únicamente a DESA SUBE")
    with psycopg.connect(dsn,connect_timeout=15) as con:
        with con.transaction():
            con.execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY")
            actual = {t: leer_dias(con,t) for t in CAMPOS}
            resultado = plan(origen,actual)
            resultado["bytes_postgres"] = con.execute("SELECT pg_database_size(current_database())").fetchone()[0]
    print(json.dumps(resultado,default=str,ensure_ascii=False,indent=2))


if __name__ == "__main__":
    cli()
