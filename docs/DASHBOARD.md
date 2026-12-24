# Dashboard SUBE — Streamlit

Aplicación de portfolio en Python/Streamlit, cuatro páginas: Panorama, Territorio y servicios, Tarjetas y cobertura, Calidad y fuentes. Consume exclusivamente `de_sube_datamart` con el rol de lectura `sube_dashboard`; no contiene secretos, no altera tablas y no usa datos del empleador.

## Inicio local en Windows

Desde la raíz del repo en rama `desarrollo/dashboard`:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r dashboard/requirements.txt
.\.venv\Scripts\python.exe -m streamlit run dashboard/app.py
```

Configurar la credencial de solo lectura de Neon DESA en `.streamlit/secrets.toml` (excluido de Git) o variable de entorno `SUBE_DATABASE_URL`. Formato TOML, **ejemplo sin credencial real**:

```toml
[database]
url = "<connection string SSL del usuario sube_dashboard, rama DESA>"
```

Nunca subir el archivo de secretos al repositorio ni usar credenciales de propietario / ETL. La aplicación valida rol y modo SSL, utiliza transacciones READ ONLY, límite de ejecución y caché de 15 minutos.

## Publicación

**[Dashboard publicado](https://sube-movilidad-gp.streamlit.app/)** — acceso público a datos abiertos, ambiente DESA.

En [Streamlit Community Cloud](https://share.streamlit.io/), crear app desde GitHub:
- Repo: Guiyerm/SUBE.
- Rama: desarrollo/dashboard.
- Entrada: dashboard/app.py.
- Python: 3.12.
- Configuración: Secrets con el TOML anterior; introducir solo en configuración privada del servicio, previa autorización de Guillermo. No guardar en Git.

## Pruebas

Instalar pytest localmente y ejecutar desde la raíz:

```powershell
.\.venv\Scripts\python.exe -m pip install pytest
.\.venv\Scripts\python.exe -m pytest -q tests/test_dashboard.py
```

Pruebas ejecutadas 24/12/2026: 4 passed, con datos de prueba y acceso simulado. Se comprobaron KPIs, filtros de modo/AMBA/fecha, las cuatro páginas, TOTAL independiente del filtro modal, estado sin datos y errores sin revelar secretos. Consultas reales del rol `sube_dashboard` en Neon se validaron anteriormente en 4CON/DM; conexión directa desde el equipo de pruebas devolvió OperationalError (no se muestra la URL). **Despliegue verificado el 24/12/2026.** Se corrigió la importación del paquete en Community Cloud (ruta del repositorio), se repitieron las cuatro pruebas locales y se reinició la app. Con usuario lector SSL y datos reales, las cuatro páginas funcionaron; panorama 3.447.720.912 usos / 356 días, AMBA 2.630.918.216 usos, tarjetas TOTAL 1.389.058.018, 2.065 grupos con ambas fuentes; revisión 622.096 usos, preliminares 195.839.140 (5,68%). Confirmado acceso público; se restauraron filtros nacionales.

## Semántica

- Usos = transacciones netas, no pasajeros. KPI media por día usa fechas observadas.
- Rankings mensuales usan meses completos disponibles; último mes puede estar truncado por cobertura de la fuente.
- Tarjetas-día segmentadas: TOTAL y modos se visualizan de forma separada; TOTAL no se suma con los modos; no son personas ni únicas anuales. Cobertura compara agregados independientes por fecha, transporte y AMBA, no calcula una tasa sin validar la metodología.
- Incidencias y registros preliminares se muestran sin corregir ni ocultar cifras.
