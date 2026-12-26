"""Pruebas de UI con datos de prueba explícitos; no necesitan Neon ni credenciales."""
from datetime import date
from pathlib import Path
from unittest.mock import patch
import pandas as pd
from streamlit.testing.v1 import AppTest

APP=Path(__file__).resolve().parents[1]/"dashboard"/"app.py"
D1,D2=date(2026,1,1),date(2026,1,2)

def mock_query(name,params=None):
    if name=="cobertura":
        return pd.DataFrame([dict(desde=D1,hasta=D2,hasta_usos=D2,fecha_proceso_usos="20261224",hasta_tarjetas=D1,fecha_proceso_tarjetas="20261223")])
    p=params
    modes=p["modos"]
    regions=p["regiones"]
    base=[]
    for d,n in [(D1,10),(D2,20)]:
        for m in ["COLECTIVO","TREN"]:
            for a in [True,False]:
                if d < p.get("desde",D1) or d > p.get("hasta",D2) or a not in regions or m not in modes:continue
                base.append(dict(fecha_transporte=d,tipo_transporte=m,amba=a,tipo_dia_general="FERIADO_NACIONAL" if d==D1 else "DIA_SEMANA",cantidad_usos=n,cantidad_usos_preliminares=0,cantidad_usos_revision=0,cantidad_registros=1,fecha_proceso_max="20261224",flag_feriado_nacional=d==D1,flag_turistico=False,flag_no_laborable_general=False))
    if name=="usos":return pd.DataFrame(base)
    if name=="variacion":
        return pd.DataFrame([dict(fecha_transporte=b["fecha_transporte"],tipo_transporte=b["tipo_transporte"],amba=b["amba"],cantidad_usos=b["cantidad_usos"],cantidad_usos_anterior=None,variacion_usos=None,variacion_pct=None) for b in base])
    if name=="tarjetas":
        rows=[dict(fecha_transporte=b["fecha_transporte"],tipo_transporte=b["tipo_transporte"],amba=b["amba"],es_total=False,tarjetas_dia_segmentadas=5,tarjetas_dia_preliminares=0,cantidad_segmentos=1,segmentos_total_supera_modos=0,segmentos_modos_incompletos=0,segmentos_genero_no_documentado=0) for b in base]
        rows += [dict(fecha_transporte=d,tipo_transporte="TOTAL",amba=a,es_total=True,tarjetas_dia_segmentadas=7,tarjetas_dia_preliminares=0,cantidad_segmentos=1,segmentos_total_supera_modos=0,segmentos_modos_incompletos=0,segmentos_genero_no_documentado=0) for d in [D1,D2] for a in regions if p.get("desde",D1)<=d<=p.get("hasta",D2)]
        return pd.DataFrame(rows)
    if name=="cobertura_cruce":
        return pd.DataFrame([dict(fecha_transporte=b["fecha_transporte"],tipo_transporte=b["tipo_transporte"],amba=b["amba"],estado_cobertura="AMBAS",cantidad_usos=b["cantidad_usos"],tarjetas_dia_segmentadas=5) for b in base])
    if name=="ranking":
        return pd.DataFrame([dict(id_servicio="a"*64,nombre_empresa="EMPRESA PRUEBA",linea="123",tipo_transporte="COLECTIVO",amba=True,jurisdiccion="PROVINCIAL",provincia_geografica="BUENOS AIRES",cantidad_usos=30,cantidad_usos_preliminares=0,cantidad_usos_revision=0,dias_con_datos=2)])
    if name=="territorio":
        return pd.DataFrame([dict(provincia_geografica="BUENOS AIRES",jurisdiccion="PROVINCIAL",tipo_transporte="COLECTIVO",amba=True,cantidad_usos=30,cantidad_usos_preliminares=0,cantidad_usos_revision=0)])
    raise AssertionError(name)

def verify(at):
    assert not at.exception
    assert not at.error, [x.value for x in at.error]

def test_panorama_y_filtros():
    with patch("dashboard.data_access.query",side_effect=mock_query):
        at=AppTest.from_file(str(APP)).run()
        verify(at)
        assert at.metric[0].value=="120"
        assert at.metric[2].value=="—"
        assert any("Usos hasta 02/01/2026" in x.value and "24/12/2026" in x.value for x in at.markdown)
        assert any("Tarjetas hasta 01/01/2026" in x.value and "23/12/2026" in x.value for x in at.markdown)
        assert any("Intensidad mensual" in x.value for x in at.subheader)
        at.selectbox[1].select("AMBA").run()
        verify(at)
        assert at.metric[0].value=="60"
        at.multiselect[0].set_value(["COLECTIVO"]).run()
        verify(at)
        assert at.metric[0].value=="30"
        at.date_input[0].set_value((D2,D2)).run()
        verify(at)
        assert at.metric[0].value=="20"
        at.multiselect[0].set_value([]).run()
        verify(at)
        assert at.info

def test_paginas():
    with patch("dashboard.data_access.query",side_effect=mock_query):
        at=AppTest.from_file(str(APP)).run()
        for pagina in ["Territorio y servicios","Tarjetas y cobertura","Calidad y fuentes"]:
            at.selectbox[0].select(pagina).run()
            verify(at)
            assert at.subheader
        at.selectbox[0].select("Tarjetas y cobertura").run()
        verify(at)
        assert at.metric[0].value=="28"
        at.multiselect[0].set_value(["COLECTIVO"]).run()
        verify(at)
        assert at.metric[0].value=="28", "TOTAL no debe depender del filtro de modo"

def test_sin_datos():
    with patch("dashboard.data_access.query",return_value=pd.DataFrame([dict(desde=None,hasta=None,fecha_proceso=None)])):
        at=AppTest.from_file(str(APP)).run()
        verify(at)
        assert at.info

def test_fallo_conexion_no_expone_secretos():
    with patch("dashboard.data_access.query",side_effect=RuntimeError("password=NO_DEBE_MOSTRARSE")):
        at=AppTest.from_file(str(APP)).run()
        assert not at.exception
        assert at.error
        assert "NO_DEBE_MOSTRARSE" not in at.error[0].value

def test_variacion_calendario_y_mes_parcial():
    """Compara semanas completas y no inventa observaciones faltantes."""
    def mock_full(name,params=None):
        if name=="cobertura":
            return pd.DataFrame([dict(desde=D1,hasta=date(2026,1,14),hasta_usos=date(2026,1,14),fecha_proceso_usos="20261224",hasta_tarjetas=D1,fecha_proceso_tarjetas="20261223")])
        if name=="usos":
            return pd.DataFrame([dict(fecha_transporte=d.date(),tipo_transporte="COLECTIVO",amba=True,tipo_dia_general="DIA_SEMANA",cantidad_usos=10 if d.day<=7 else 20,cantidad_usos_preliminares=0,cantidad_usos_revision=0) for d in pd.date_range(D1,date(2026,1,14))])
        if name=="variacion":
            return pd.DataFrame()
        raise AssertionError(name)
    with patch("dashboard.data_access.query",side_effect=mock_full):
        at=AppTest.from_file(str(APP)).run()
        verify(at)
        assert at.metric[2].value=="100,0%"
    def mock_gap(name,params=None):
        result=mock_full(name,params)
        if name=="usos":
            result=result[result.fecha_transporte != date(2026,1,4)]
        return result
    with patch("dashboard.data_access.query",side_effect=mock_gap):
        at=AppTest.from_file(str(APP)).run()
        verify(at)
        assert at.metric[2].value=="—"

def test_ejes_unidades_sin_reescalar_datos():
    import json
    def mock_millones(name,params=None):
        result=mock_query(name,params)
        if name=="usos":
            result["cantidad_usos"] *= 1_000_000
        return result
    with patch("dashboard.data_access.query",side_effect=mock_millones):
        at=AppTest.from_file(str(APP)).run()
        verify(at)
        assert at.metric[0].value=="120.000.000"
        specs=[json.loads(e.proto.spec) for e in at if e.type=="vega_lite_chart"]
        assert len(specs)==4
        for spec in specs:
            enc=spec["encoding"]
            eje=next(e for e in (enc.get("x",{}),enc.get("y",{})) if e.get("type")=="quantitative")
            assert "(millones)" in eje["title"]
            assert "/ 1000000" in eje["axis"]["labelExpr"]
            # Los tooltips continúan leyendo cantidades originales, no el rótulo del eje.
            assert any(x.get("field")==eje["field"] for x in enc["tooltip"])
