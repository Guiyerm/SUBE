"""Dashboard público de datos abiertos SUBE. Ejecutar desde la raíz del repo."""
from datetime import date
from decimal import Decimal
import altair as alt
import pandas as pd
import streamlit as st
# Community Cloud ejecuta el archivo desde dashboard/; asegurar importación desde repo.
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from dashboard.data_access import query

st.set_page_config(page_title="SUBE | Movilidad en datos", page_icon="🚌", layout="wide")

MODOS = ["COLECTIVO", "TREN", "SUBTE", "LANCHAS"]
PALETA = ["#087E83", "#1D4E89", "#E28C38", "#7D5CA6"]
DIAS = {
    "DIA_SEMANA": "Día de semana", "FIN_SEMANA": "Fin de semana",
    "FERIADO_NACIONAL": "Feriado nacional", "TURISTICO": "Turístico",
    "NO_LABORABLE_GENERAL": "No laborable general",
}
MES = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"]

def fmt(n, dec=0):
    if n is None or pd.isna(n):
        return "—"
    # Convención argentina: punto de miles y coma decimal.
    return f"{n:,.{dec}f}".replace(",", "\u00a0").replace(".", ",").replace("\u00a0", ".")

def pct(num, den):
    return 100 * num / den if den else None

def to_csv(frame):
    return frame.to_csv(index=False).encode("utf-8-sig")

def mes_label(d):
    return f"{MES[d.month-1]} {d.year}"

def tipos(frame):
    f = frame.copy()
    f["Región"] = f["amba"].map({True:"AMBA", False:"Resto del país"})
    return f

def color_modo():
    return alt.Color("tipo_transporte:N", title="Modo", scale=alt.Scale(domain=MODOS, range=PALETA))

def grafico_linea(frame, medida, titulo):
    serie = frame.groupby(["fecha_transporte","tipo_transporte"], as_index=False)[medida].sum()
    chart = alt.Chart(serie).mark_line(point=False, strokeWidth=2).encode(
        x=alt.X("fecha_transporte:T",title="Fecha",axis=alt.Axis(format="%d/%m")),
        y=alt.Y(f"{medida}:Q",title=titulo,axis=alt.Axis(format="~s")),
        color=color_modo(),
        tooltip=[alt.Tooltip("fecha_transporte:T",title="Fecha",format="%d/%m/%Y"),
                 alt.Tooltip("tipo_transporte:N",title="Modo"),alt.Tooltip(f"{medida}:Q",title=titulo,format=",")]
    ).properties(height=310).interactive()
    st.altair_chart(chart,width="stretch")

def aviso_calidad(usos):
    rev = int(usos["cantidad_usos_revision"].sum())
    pre = int(usos["cantidad_usos_preliminares"].sum())
    total = int(usos["cantidad_usos"].sum())
    if rev or pre:
        st.info(f"Calidad del corte: {fmt(pre)} usos preliminares ({fmt(pct(pre,total),2)}%) y {fmt(rev)} usos en filas con posible reclasificación de jurisdicción. Se mantienen en los totales publicados; no representan errores confirmados.")

def panorama(p):
    usos = query("usos",p)
    if usos.empty:
        st.warning("No se publicaron usos para esta selección.")
        return
    usos["fecha_transporte"] = pd.to_datetime(usos["fecha_transporte"])
    total = int(usos.cantidad_usos.sum())
    dias = usos.fecha_transporte.nunique()
    prelim = int(usos.cantidad_usos_preliminares.sum())
    c1,c2,c3,c4=st.columns(4)
    c1.metric("Usos publicados",fmt(total),help="Transacciones netas agregadas, no pasajeros únicos.")
    c2.metric("Días observados",fmt(dias))
    c3.metric("Media por día observado",fmt(total/dias))
    c4.metric("Usos preliminares",f"{fmt(pct(prelim,total),2)}%" if total else "—")
    aviso_calidad(usos)
    st.subheader("Evolución diaria")
    grafico_linea(usos,"cantidad_usos","Usos")
    c1,c2=st.columns(2)
    with c1:
        st.subheader("Distribución por medio y región")
        g=tipos(usos).groupby(["tipo_transporte","Región"],as_index=False).cantidad_usos.sum()
        chart=alt.Chart(g).mark_bar(cornerRadiusTopLeft=4,cornerRadiusTopRight=4).encode(
            x=alt.X("tipo_transporte:N",title=None,sort=MODOS),
            y=alt.Y("cantidad_usos:Q",title="Usos",axis=alt.Axis(format="~s")),
            color=alt.Color("Región:N",scale=alt.Scale(domain=["AMBA","Resto del país"],range=["#087E83","#E28C38"])),
            tooltip=["tipo_transporte","Región",alt.Tooltip("cantidad_usos:Q",format=",")]
        ).properties(height=280)
        st.altair_chart(chart,width="stretch")
    with c2:
        st.subheader("Demanda media por tipo de día")
        g=usos.groupby(["fecha_transporte","tipo_dia_general"],as_index=False).cantidad_usos.sum()
        g=g.groupby("tipo_dia_general",as_index=False).agg(media=("cantidad_usos","mean"),dias=("fecha_transporte","nunique"))
        g["Tipo de día"]=g.tipo_dia_general.map(DIAS)
        st.altair_chart(alt.Chart(g).mark_bar(color="#1D4E89",cornerRadiusEnd=4).encode(
            y=alt.Y("Tipo de día:N",title=None,sort="-x"),
            x=alt.X("media:Q",title="Usos por día observado",axis=alt.Axis(format="~s")),
            tooltip=["Tipo de día","dias",alt.Tooltip("media:Q",format=",.0f")]
        ).properties(height=280),width="stretch")
        st.caption("Asociación descriptiva; no mide causalidad. Feriado, turismo y no laborable tienen prioridad sobre fin de semana.")
    with st.expander("Variaciones diarias y descarga"):
        var=query("variacion",p)
        if not var.empty:
            st.caption("Por modo y región frente al día inmediatamente anterior. Sin fecha anterior o denominador cero, porcentaje nulo.")
            st.dataframe(var,width="stretch",hide_index=True)
        st.download_button("Descargar usos diarios filtrados (CSV)",to_csv(usos),"sube_usos_diarios.csv","text/csv")

def territorio(p, desde, hasta):
    meses = [d.date() for d in pd.date_range(pd.Timestamp(desde).replace(day=1),pd.Timestamp(hasta).replace(day=1),freq="MS")]
    seleccion=st.multiselect("Meses de negocio",meses,default=[meses[-1]],format_func=mes_label,key="meses")
    st.caption("Grano mensual: se incluye todo lo publicado de cada mes seleccionado, no se recortan días individuales. El último mes puede estar incompleto.")
    if not seleccion:
        st.info("Elegí al menos un mes.")
        return
    params={"meses":seleccion,"modos":p["modos"],"regiones":p["regiones"]}
    ranking=query("ranking",params)
    geo=query("territorio",params)
    if geo.empty:
        st.warning("No hay registros para los meses y filtros elegidos.")
        return
    total=int(geo.cantidad_usos.sum())
    c1,c2=st.columns(2)
    c1.metric("Usos del período mensual",fmt(total))
    c2.metric("Usos preliminares",f"{fmt(pct(int(geo.cantidad_usos_preliminares.sum()),total),2)}%" if total else "—")
    st.subheader("Ranking de servicios")
    if not ranking.empty:
        top=ranking.head(15).copy()
        top["Servicio"]=top["linea"]+" · "+top["nombre_empresa"]+" · "+top["id_servicio"].str[:6]
        st.altair_chart(alt.Chart(top).mark_bar(color="#087E83",cornerRadiusEnd=3).encode(
            y=alt.Y("Servicio:N",title=None,sort="-x",axis=alt.Axis(labelLimit=325)),
            x=alt.X("cantidad_usos:Q",title="Usos",axis=alt.Axis(format="~s")),
            tooltip=["linea","nombre_empresa","tipo_transporte","jurisdiccion",alt.Tooltip("cantidad_usos:Q",format=",")]
        ).properties(height=420),width="stretch")
        st.caption("Top 15 visual; descarga disponible para los 50 servicios principales. Cada servicio conserva los siete atributos de identidad.")
        with st.expander("Detalle del ranking"):
            st.dataframe(ranking.drop(columns=["id_servicio"]),hide_index=True,width="stretch")
            st.download_button("Descargar top 50 (CSV)",to_csv(ranking),"sube_ranking.csv","text/csv")
    st.subheader("Usos por provincia informada")
    geo["Provincia"]=geo.provincia_geografica.fillna("Sin geografía determinada")
    g=geo.groupby("Provincia",as_index=False).cantidad_usos.sum()
    st.altair_chart(alt.Chart(g).mark_bar(color="#1D4E89",cornerRadiusEnd=4).encode(
        y=alt.Y("Provincia:N",title=None,sort="-x",axis=alt.Axis(labelLimit=220)),
        x=alt.X("cantidad_usos:Q",title="Usos",axis=alt.Axis(format="~s")),
        tooltip=["Provincia",alt.Tooltip("cantidad_usos:Q",format=",")]
    ).properties(height=max(300,len(g)*23)),width="stretch")
    st.caption("Provincia de servicio declarada por el origen. JN y datos sin provincia se presentan como desconocidos, no se imputan por AMBA.")
    st.download_button("Descargar agregados territoriales (CSV)",to_csv(geo),"sube_territorio.csv","text/csv")

def tarjetas(p):
    tarjetas=query("tarjetas",p)
    cruce=query("cobertura_cruce",p)
    if tarjetas.empty:
        st.warning("No se publicaron tarjetas para esta selección.")
        return
    total=tarjetas.loc[tarjetas.es_total].copy()
    medios=tarjetas.loc[~tarjetas.es_total].copy()
    st.warning("Tarjetas-día segmentadas: no son personas ni tarjetas únicas del período. Una tarjeta puede usar más de un medio; no sumar TOTAL con modos. No calculamos usos por tarjeta hasta validar la metodología.")
    c1,c2,c3=st.columns(3)
    c1.metric("TOTAL publicado (todos los modos)",fmt(int(total.tarjetas_dia_segmentadas.sum())),help="Por fecha y AMBA seleccionados; independiente del filtro de modo.")
    c2.metric("Segmentos TOTAL en revisión",fmt(int(total.segmentos_total_supera_modos.sum())),help="Cantidad de filas; TOTAL superior a la suma por medios.")
    c3.metric("Grupos con ambas fuentes",fmt(int((cruce.estado_cobertura=="AMBAS").sum())))
    st.subheader("Tarjetas-día por medio seleccionado")
    if not medios.empty:
        medios["fecha_transporte"]=pd.to_datetime(medios.fecha_transporte)
        grafico_linea(medios,"tarjetas_dia_segmentadas","Tarjetas-día segmentadas")
    st.subheader("TOTAL diario publicado")
    if not total.empty:
        total["fecha_transporte"]=pd.to_datetime(total.fecha_transporte)
        g=tipos(total).groupby(["fecha_transporte","Región"],as_index=False).tarjetas_dia_segmentadas.sum()
        st.altair_chart(alt.Chart(g).mark_line(strokeWidth=2).encode(x=alt.X("fecha_transporte:T",title="Fecha"),y=alt.Y("tarjetas_dia_segmentadas:Q",title="TOTAL segmentado",axis=alt.Axis(format="~s")),color="Región:N",tooltip=["fecha_transporte","Región",alt.Tooltip("tarjetas_dia_segmentadas:Q",format=",")]).properties(height=260).interactive(),width="stretch")
    st.subheader("Cobertura de las dos fuentes")
    if not cruce.empty:
        resumen=cruce.groupby("estado_cobertura",as_index=False).size().rename(columns={"estado_cobertura":"Estado","size":"Grupos"})
        st.dataframe(resumen,hide_index=True,width="stretch")
        st.caption("Coincidencia por fecha, modo y AMBA, sin mezclar las granularidades. Si una fuente no informa una fila, la ausencia se mantiene como nulo, incluso si la otra informa cero.")
    st.download_button("Descargar tarjetas-día (CSV, TOTAL separado por es_total)",to_csv(tarjetas),"sube_tarjetas.csv","text/csv")

def fuente_y_calidad(p):
    usos=query("usos",p)
    cards=query("tarjetas",p)
    st.subheader("Controles de calidad publicados")
    if not usos.empty:
        aviso_calidad(usos)
        st.metric("Usos en revisión",fmt(int(usos.cantidad_usos_revision.sum())))
    if not cards.empty:
        # Se muestran los niveles de forma independiente: no sumar incidencias entre modos y TOTAL.
        g=cards.groupby("tipo_transporte",as_index=False)[["cantidad_segmentos","segmentos_total_supera_modos","segmentos_modos_incompletos","segmentos_genero_no_documentado"]].sum()
        st.dataframe(g,hide_index=True,width="stretch")
        st.caption("Conteos de filas/segmentos, no personas. Las incidencias pueden solaparse; TOTAL se presenta separado. Género X conservado sin interpretación.")
    st.subheader("Trazabilidad del proyecto")
    st.markdown("""
**PRELANDING → 1RAW → 2CUR → 3REF → 4CON → DM → Streamlit**

- Los archivos oficiales se conservan por versión y hash.
- Las capas tipificadas y refinadas mantienen lote y ordinal; los hechos usan claves de negocio.
- 4CON usa vistas, DM materializa agregados. Esta app solo tiene permisos de lectura sobre DM.
- [Fuente oficial de usos SUBE](https://datos.transporte.gob.ar/dataset/sube-cantidad-de-transacciones-usos-por-fecha)
- [Datos de usuarios SUBE](https://datos.transporte.gob.ar/dataset/7ecd466b-5c6d-443a-9b99-f245f9d9c654)
- [Calendario oficial](https://www.argentina.gob.ar/feriados)
- [Repositorio y controles](https://github.com/Guiyerm/SUBE/tree/desarrollo/con)
""")
    st.caption("Proyecto de portfolio de Guillermo Pintos. Datos abiertos; no representa a SUBE ni a una entidad bancaria.")

def main():
    st.markdown("### 🚌 SUBE · MOVILIDAD EN DATOS")
    st.title("Transporte público argentino")
    st.caption("Observatorio de demanda | Datos abiertos · Ingeniería de datos · Ambiente de desarrollo")
    try:
        info=query("cobertura")
        if info.empty or pd.isna(info.iloc[0].desde) or pd.isna(info.iloc[0].hasta):
            st.info("El Data Mart todavía no tiene datos publicados.")
            return
        desde=pd.Timestamp(info.iloc[0].desde).date()
        hasta=pd.Timestamp(info.iloc[0].hasta).date()
        fp=str(info.iloc[0].fecha_proceso)
        st.caption(f"Cobertura: {desde:%d/%m/%Y} al {hasta:%d/%m/%Y} · Última ingesta: {fp[6:8]}/{fp[4:6]}/{fp[:4]} · Actualización de caché cada 15 minutos")
        pagina=st.sidebar.radio("Explorar",["Panorama","Territorio y servicios","Tarjetas y cobertura","Calidad y fuentes"])
        st.sidebar.header("Filtros")
        modos=st.sidebar.multiselect("Medio de transporte",MODOS,default=MODOS)
        region=st.sidebar.selectbox("Región",["Todas","AMBA","Resto del país"])
        regiones=[True,False] if region=="Todas" else [region=="AMBA"]
        if not modos:
            st.info("Seleccioná al menos un modo de transporte.")
            return
        p={"modos":modos,"regiones":regiones}
        if pagina=="Territorio y servicios":
            territorio(p,desde,hasta)
        else:
            rango=st.sidebar.date_input("Fecha de transporte",value=(desde,hasta),min_value=desde,max_value=hasta)
            if not isinstance(rango,tuple) or len(rango)!=2:
                st.info("Elegí fecha inicial y final.")
                return
            p.update(desde=rango[0],hasta=rango[1])
            if pagina=="Panorama": panorama(p)
            elif pagina=="Tarjetas y cobertura": tarjetas(p)
            else: fuente_y_calidad(p)
        st.sidebar.divider()
        st.sidebar.caption("Datos abiertos · 2026 · No sumar transacciones con cantidad de tarjetas.")
    except Exception:
        # No mostrar errores que puedan contener credenciales o datos de infraestructura.
        st.error("No se pudo consultar el Data Mart. Revisá la conexión configurada o intentá nuevamente en unos minutos.")

main()
