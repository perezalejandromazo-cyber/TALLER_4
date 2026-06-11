# Evaluación 4 – Técnicas de Programación
## Paradigma Declarativo · PostgreSQL
**Universidad de Antioquia – Facultad de Ingeniería**

---

## Descripción

Script PostgreSQL que alimenta los cambios diarios de los 2 últimos meses
para 4 monedas (CAD, COP, EUR, JPY), con validaciones declarativas mediante
UPSERT (`ON CONFLICT`) tanto para la existencia de la moneda como para la
existencia del cambio diario.

---

## Archivos del proyecto

| Archivo | Descripción |
|---|---|
| `01_DDL_CrearBaseDeDatos.sql` | Crea la BD `Monedas`, las tablas `Moneda`, `CambioMoneda`, `Pais` y sus índices únicos |
| `02_DML_CargarDatosIniciales.sql` | Carga el catálogo completo de monedas del mundo y datos históricos de cambio |
| `03_Script_CambiosDiarios_Evaluacion4.sql` | **Script principal de la evaluación**: valida monedas, inserta/actualiza cambios diarios para los 2 últimos meses |

---

## Orden de ejecución

```
1. Ejecutar 01_DDL_CrearBaseDeDatos.sql
   → Crea la base de datos y las tablas

   IMPORTANTE: El archivo tiene dos partes separadas por un comentario.
   Primero ejecute solo: CREATE DATABASE Monedas;
   Luego cambie la conexión a la BD Monedas y ejecute el resto.

2. Ejecutar 02_DML_CargarDatosIniciales.sql
   → Carga el catálogo de monedas y datos históricos de cambio

3. Ejecutar 03_Script_CambiosDiarios_Evaluacion4.sql
   → Corre el script principal de la evaluación
```

---

## Requisitos cumplidos

| Requisito del enunciado | Cómo se implementa |
|---|---|
| Alimentar cambios diarios de los 2 últimos meses para 4 monedas | Bucle `WHILE` de `CURRENT_DATE - 2 meses` hasta `CURRENT_DATE`, 4 `INSERT` por día |
| Validar si el cambio existe → si existe, cambiar el valor | `ON CONFLICT (IdMoneda, Fecha) DO UPDATE SET Cambio = EXCLUDED.Cambio` |
| Validar si la moneda no existe → agregarla | `ON CONFLICT (Moneda) DO NOTHING` usando el índice único `ixMoneda` |

---

## Correcciones aplicadas sobre la versión original

1. **`ON CONFLICT (Moneda)` en lugar de `ON CONFLICT (Id)`**
   El índice único del DDL está sobre la columna `Moneda` (nombre), no sobre `Id`.
   Usar `ON CONFLICT (Moneda)` es la detección correcta de duplicado por clave de negocio.

2. **Ids resueltos dinámicamente**
   En lugar de asumir `CAD=27, COP=35, EUR=49, JPY=73`, el script consulta el Id
   real con `SELECT Id FROM Moneda WHERE Sigla = '...'` después del PASO 1.
   Funciona en cualquier entorno.

3. **Resincronización de secuencias SERIAL con `setval()`**
   El DML oficial inserta filas con Id explícito, desincronizando la secuencia interna.
   Se agrega `setval(pg_get_serial_sequence(...), MAX(Id))` para evitar colisiones futuras.

---

## Motor requerido

- PostgreSQL 10 o superior  
- Compatible con pgAdmin 4 y psql
