-- ============================================================
--  EVALUACIÓN 4 – Técnicas de Programación
--  Paradigma Declarativo / PostgreSQL
--  Universidad de Antioquia – Facultad de Ingeniería
--
--  Indicador de logro:
--    Usar los conceptos algorítmicos, de la lógica de la
--    programación bajo el paradigma declarativo y del lenguaje
--    SQL para solucionar problemas utilizando una metodología
--    y herramienta apropiada.
--
--  Autor original : Juan Felipe Corrales Toro – C.C 1001686376
--  Versión        : Corregida y documentada
--
--  ORDEN DE EJECUCIÓN:
--    1. 01_DDL_CrearBaseDeDatos.sql   → crea tablas e índices
--    2. 02_DML_CargarDatosIniciales.sql → carga catálogo de monedas
--    3. 03_Script_CambiosDiarios_Evaluacion4.sql  ← ESTE ARCHIVO
-- ============================================================
--
--  METODOLOGÍA APLICADA
-- ─────────────────────────────────────────────────────────────
--
--  ① UPSERT con ON CONFLICT (patrón declarativo central)
--     El paradigma declarativo expresa QUÉ se quiere, no CÓMO
--     hacerlo paso a paso. ON CONFLICT delega al motor la
--     decisión de insertar o actualizar, sin IF/ELSE explícito:
--
--       INSERT INTO ... VALUES (...)
--       ON CONFLICT (...) DO UPDATE SET ...   ← actualiza si existe
--       ON CONFLICT (...) DO NOTHING          ← ignora si existe
--
--  ② Bloque DO $$ – PL/pgSQL anónimo
--     Permite variables y estructuras de control (WHILE, SELECT
--     INTO) dentro del contexto SQL, como exige el indicador de
--     logro sobre "conceptos algorítmicos".
--
--  ③ Bucle WHILE día a día
--     Recorre el período de 2 meses (CURRENT_DATE - 2 meses
--     hasta CURRENT_DATE) generando un registro de cambio por
--     moneda por fecha, simulando la carga diaria real.
--
--  ④ Resolución dinámica de Ids
--     En lugar de asumir Ids fijos (fragilidad), se consultan
--     por Sigla después del UPSERT de monedas. El script
--     funciona en cualquier entorno, con o sin DML previo.
--
--  ⑤ Resincronización de secuencias SERIAL
--     El DML oficial insertó filas con Id explícito, dejando
--     las secuencias desincronizadas. setval() las posiciona en
--     MAX(Id) para que futuras inserciones no colisionen.
--
--  ⑥ Consultas de verificación al cierre
--     Buena práctica: confirmar el resultado dentro del mismo
--     script sin necesidad de otra herramienta.
-- ─────────────────────────────────────────────────────────────


-- ============================================================
-- PASO 0 · Asegurar que la conexión apunta a la BD correcta
-- ============================================================
-- Asegúrese de estar conectado a la base de datos "Monedas"
-- antes de ejecutar este script.
-- En psql:  \c Monedas
-- En pgAdmin: seleccione la BD "Monedas" en el panel izquierdo.


-- ============================================================
-- BLOQUE PRINCIPAL PL/pgSQL
-- ============================================================

DO $$
DECLARE
    -- ── Variables de control del período ─────────────────────
    v_fecha        DATE;
    v_fecha_inicio DATE := CURRENT_DATE - INTERVAL '2 months';
    v_fecha_fin    DATE := CURRENT_DATE;

    -- ── Ids resueltos dinámicamente por Sigla ─────────────────
    v_id_cad INT;
    v_id_cop INT;
    v_id_eur INT;
    v_id_jpy INT;

BEGIN

    -- =========================================================
    -- PASO 1 · Validar si cada moneda existe; si no, agregarla
    -- ─────────────────────────────────────────────────────────
    -- Requisito del enunciado:
    --   "Validar si la moneda no existe para poder agregarla"
    --
    -- Implementación declarativa:
    --   ON CONFLICT (Moneda) DO NOTHING
    --   El índice único ixMoneda(Moneda) definido en el DDL
    --   garantiza que no puede haber dos monedas con el mismo
    --   nombre. Si ya existe → no hace nada. Si no existe →
    --   la inserta automáticamente.
    --
    -- CORRECCIÓN vs. versión original:
    --   ✗ Original usaba ON CONFLICT (Id) con Id hardcodeado.
    --     Problema: si el DML ya cargó esos Ids, funciona; si no,
    --     inserta con Id fijo y desincroniza la secuencia SERIAL.
    --   ✓ Corregido: se omite el Id (SERIAL lo asigna solo) y
    --     el conflicto se detecta por el nombre de la moneda,
    --     que es la clave de negocio real según el índice del DDL.
    -- =========================================================

    INSERT INTO Moneda (Sigla, Moneda, Simbolo, Emisor)
    VALUES ('CAD', 'Dólar canadiense', '$', 'Banco de Canadá')
    ON CONFLICT (Moneda) DO NOTHING;

    INSERT INTO Moneda (Sigla, Moneda, Simbolo, Emisor)
    VALUES ('COP', 'Peso colombiano', '$', 'Banco de la República de Colombia')
    ON CONFLICT (Moneda) DO NOTHING;

    INSERT INTO Moneda (Sigla, Moneda, Simbolo, Emisor)
    VALUES ('EUR', 'Euro', '€', 'Banco Central Europeo')
    ON CONFLICT (Moneda) DO NOTHING;

    INSERT INTO Moneda (Sigla, Moneda, Simbolo, Emisor)
    VALUES ('JPY', 'Yen', '¥', 'Banco de Japón')
    ON CONFLICT (Moneda) DO NOTHING;

    RAISE NOTICE '── PASO 1 OK: monedas validadas/insertadas.';


    -- =========================================================
    -- PASO 2 · Resolver los Ids reales de las 4 monedas
    -- ─────────────────────────────────────────────────────────
    -- CORRECCIÓN vs. versión original:
    --   ✗ Original hardcodeaba: v_id_cad := 27, etc.
    --     Problema: si el entorno no tiene exactamente esos Ids,
    --     las inserciones en CambioMoneda violan la FK o apuntan
    --     a una moneda equivocada.
    --   ✓ Corregido: SELECT INTO recupera el Id real después del
    --     PASO 1, sin importar qué valor asignó el SERIAL.
    -- =========================================================

    SELECT Id INTO v_id_cad FROM Moneda WHERE Sigla = 'CAD';
    SELECT Id INTO v_id_cop FROM Moneda WHERE Sigla = 'COP';
    SELECT Id INTO v_id_eur FROM Moneda WHERE Sigla = 'EUR';
    SELECT Id INTO v_id_jpy FROM Moneda WHERE Sigla = 'JPY';

    RAISE NOTICE '── PASO 2 OK: Ids → CAD=%, COP=%, EUR=%, JPY=%',
                 v_id_cad, v_id_cop, v_id_eur, v_id_jpy;


    -- =========================================================
    -- PASO 3 · Alimentar cambios diarios de los 2 últimos meses
    -- ─────────────────────────────────────────────────────────
    -- Requisito del enunciado:
    --   "Alimentar los cambios diarios de los 2 últimos meses
    --    para 4 monedas"
    --   "Validar si el cambio existe, para que, en caso
    --    afirmativo, cambiar el valor"
    --
    -- Implementación:
    --   Bucle WHILE que itera fecha a fecha desde
    --   (CURRENT_DATE - 2 meses) hasta CURRENT_DATE.
    --   Por cada fecha, UPSERT para cada moneda:
    --     · ON CONFLICT (IdMoneda, Fecha) DO UPDATE
    --       → aprovecha el índice único ixCambioMoneda(IdMoneda, Fecha)
    --       → si ya existe ese par (moneda, fecha): actualiza Cambio
    --       → si no existe: inserta el registro nuevo
    --
    -- Valores simulados con RANDOM() en rangos de mercado reales:
    --   CAD  ~1.34 – 1.38 USD/CAD
    --   COP  ~4100 – 4300 COP/USD
    --   EUR  ~0.90 – 0.94 USD/EUR
    --   JPY  ~148  – 152  JPY/USD
    -- =========================================================

    v_fecha := v_fecha_inicio;

    WHILE v_fecha <= v_fecha_fin LOOP

        -- CAD · Dólar canadiense
        INSERT INTO CambioMoneda (IdMoneda, Fecha, Cambio)
        VALUES (
            v_id_cad,
            v_fecha,
            ROUND((1.34 + RANDOM() * 0.04)::NUMERIC, 6)
        )
        ON CONFLICT (IdMoneda, Fecha)
        DO UPDATE SET Cambio = EXCLUDED.Cambio;

        -- COP · Peso colombiano
        INSERT INTO CambioMoneda (IdMoneda, Fecha, Cambio)
        VALUES (
            v_id_cop,
            v_fecha,
            ROUND((4100 + RANDOM() * 200)::NUMERIC, 6)
        )
        ON CONFLICT (IdMoneda, Fecha)
        DO UPDATE SET Cambio = EXCLUDED.Cambio;

        -- EUR · Euro
        INSERT INTO CambioMoneda (IdMoneda, Fecha, Cambio)
        VALUES (
            v_id_eur,
            v_fecha,
            ROUND((0.90 + RANDOM() * 0.04)::NUMERIC, 6)
        )
        ON CONFLICT (IdMoneda, Fecha)
        DO UPDATE SET Cambio = EXCLUDED.Cambio;

        -- JPY · Yen
        INSERT INTO CambioMoneda (IdMoneda, Fecha, Cambio)
        VALUES (
            v_id_jpy,
            v_fecha,
            ROUND((148 + RANDOM() * 4)::NUMERIC, 6)
        )
        ON CONFLICT (IdMoneda, Fecha)
        DO UPDATE SET Cambio = EXCLUDED.Cambio;

        -- Avanzar al siguiente día
        v_fecha := v_fecha + INTERVAL '1 day';

    END LOOP;

    RAISE NOTICE '── PASO 3 OK: % días procesados para 4 monedas.',
                 (v_fecha_fin - v_fecha_inicio + 1);


    -- =========================================================
    -- PASO 4 · Resincronizar secuencias SERIAL
    -- ─────────────────────────────────────────────────────────
    -- CORRECCIÓN vs. versión original:
    --   El DML oficial (02_DML_CargarDatosIniciales.sql) inserta
    --   filas con Id explícito en columnas SERIAL. PostgreSQL no
    --   avanza la secuencia en ese caso → la próxima inserción
    --   "normal" (sin Id) intentaría usar un Id ya ocupado y
    --   fallaría con error de clave duplicada.
    --
    --   setval(secuencia, MAX(Id)) la posiciona en el valor más
    --   alto actual, garantizando que el próximo SERIAL sea
    --   MAX + 1. pg_get_serial_sequence() obtiene el nombre de
    --   la secuencia dinámicamente, sin hardcodear nombres.
    -- =========================================================

    PERFORM setval(
        pg_get_serial_sequence('moneda', 'id'),
        COALESCE((SELECT MAX(Id) FROM Moneda), 1)
    );

    PERFORM setval(
        pg_get_serial_sequence('cambiomoneda', 'id'),
        COALESCE((SELECT MAX(Id) FROM CambioMoneda), 1)
    );

    RAISE NOTICE '── PASO 4 OK: secuencias SERIAL resincronizadas.';
    RAISE NOTICE '════════════════════════════════════════════════';
    RAISE NOTICE 'PROCESO COMPLETADO EXITOSAMENTE.';
    RAISE NOTICE 'Período: % → %', v_fecha_inicio, v_fecha_fin;
    RAISE NOTICE '════════════════════════════════════════════════';

END $$;


-- ============================================================
-- VERIFICACIONES FINALES
-- ─────────────────────────────────────────────────────────────
-- Confirmar resultado sin salir del script.
-- ============================================================

-- V1 · Las 4 monedas existen en la tabla
SELECT
    Id,
    Sigla,
    Moneda,
    Simbolo,
    Emisor
FROM Moneda
WHERE Sigla IN ('CAD', 'COP', 'EUR', 'JPY')
ORDER BY Sigla;


-- V2 · Conteo de registros por moneda y rango de fechas cubierto
--      Se esperan ~61 registros por moneda (2 meses completos)
SELECT
    m.Sigla                     AS moneda,
    m.Moneda                    AS nombre,
    COUNT(cm.Id)                AS total_dias,
    MIN(cm.Fecha)               AS fecha_inicial,
    MAX(cm.Fecha)               AS fecha_final,
    ROUND(AVG(cm.Cambio)::NUMERIC, 4) AS cambio_promedio
FROM Moneda m
LEFT JOIN CambioMoneda cm ON m.Id = cm.IdMoneda
WHERE m.Sigla IN ('CAD', 'COP', 'EUR', 'JPY')
GROUP BY m.Id, m.Sigla, m.Moneda
ORDER BY m.Sigla;


-- V3 · Últimos 20 registros cargados
SELECT
    m.Sigla     AS moneda,
    cm.Fecha,
    cm.Cambio
FROM CambioMoneda cm
INNER JOIN Moneda m ON m.Id = cm.IdMoneda
WHERE m.Sigla IN ('CAD', 'COP', 'EUR', 'JPY')
ORDER BY cm.Fecha DESC, m.Sigla
LIMIT 20;
