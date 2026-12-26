# SUBE | Movilidad en datos

**[Abrir tablero interactivo público](https://sube-movilidad-gp.streamlit.app/)**

Proyecto de Guillermo Pintos para explorar la demanda de transporte público argentino, utilizando datos oficiales de SUBE, calendario de feriados y un pipeline de ingeniería de datos multicapa.

## Qué permite responder

- ¿Cómo evoluciona la demanda diaria y semanal? ¿Qué medio concentra los usos?
- ¿Cómo cambia la intensidad media entre meses completos y parciales, días hábiles, fines de semana y feriados?
- ¿Qué servicios y provincias informadas concentran mayor demanda?
- ¿Cómo evolucionan las tarjetas-día publicadas y la participación del AMBA?

Filtros por período, región y medio; series temporales, rankings y descarga de agregados. El corte de los datos y la fecha de ingesta de cada fuente se muestran por separado. Las transacciones agregadas no son pasajeros únicos; las tarjetas-día segmentadas no son personas ni tarjetas únicas del período.

## Estado del proyecto – 25/12/2026

- Tablero publicado en Streamlit Community Cloud, conectado a PostgreSQL DESA mediante un usuario de solo lectura.
- Últimos datos de ambas fuentes: **23/12/2026**, última ingesta con datos vigentes **25/12/2026**. Al momento de verificar: 3.458.099.722 usos y 1.393.240.936 tarjetas-día segmentadas del nivel TOTAL. El tablero presenta el corte real vigente.
- Segunda versión real: 1.885 altas, ninguna modificación histórica ni baja; reproceso sin cambios, verificado el 25/12.
- Carga incremental conciliada y control de duplicación. Retención móvil anual. Descarga y procesamiento automático diario de ambos archivos todavía no habilitado de punta a punta: la fuente oficial devuelve HTTP 503 en nube al comprobar con HTTPS normal. Se controla diariamente y se reciben los CSV oficiales manualmente mientras persista la incidencia. No se desactiva TLS ni se publica un lote incompleto.
- Producción intacta; ambientes separados. No se usa información laboral ni se publican credenciales.

## Arquitectura

```mermaid
flowchart LR
  A[CSV de usos y tarjetas + calendario] --> L[PRELANDING]
  L --> R[1RAW]
  R --> C[2CUR]
  C --> F[3REF]
  F --> K[4CON]
  K --> DM[Datamart]
  DM --> S[Streamlit]
```

Python · PostgreSQL (Neon) · DBeaver · GitHub · Streamlit. Manifiestos SHA-256, claves de negocio, hashes por registro, controles de calidad, incremental por día, bitácoras de ejecuciones y cambios.

## Fuentes y documentación

- [Usos SUBE (catálogo oficial)](https://datos.transporte.gob.ar/dataset/sube-cantidad-de-transacciones-usos-por-fecha), licencia [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
- [Usuarios SUBE](https://datos.transporte.gob.ar/dataset/7ecd466b-5c6d-443a-9b99-f245f9d9c654).
- [Calendario oficial de feriados](https://www.argentina.gob.ar/feriados).
- [Modelo, perfilado y documentación técnica](https://github.com/Guiyerm/SUBE/tree/desarrollo/automatizacion).
- [Modelo 4CON y Data Mart](https://github.com/Guiyerm/SUBE/blob/desarrollo/automatizacion/docs/4CON_DM.md).
- [Interfaz y pruebas del tablero](https://github.com/Guiyerm/SUBE/blob/desarrollo/dashboard/docs/DASHBOARD.md).

Proyecto de portfolio independiente; no representa al organismo proveedor.
