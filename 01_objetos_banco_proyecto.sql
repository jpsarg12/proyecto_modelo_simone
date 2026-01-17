USE banco_proyecto
-- =====================
-- VISTAS
-- =====================

DROP VIEW IF EXISTS vista_prestamos_vigentes;
CREATE VIEW vista_prestamos_vigentes AS
SELECT
  p.id_prestamo,
  p.fecha_otorgamiento,
  p.monto_original,
  p.tasa_interes,
  p.plazo_meses,
  c.id_cliente,
  c.nombre_completo,
  c.cuit,
  c.segmento_cliente,
  s.id_sucursal,
  s.nombre_sucursal,
  ep.descripcion AS estado_prestamo
FROM prestamo p
JOIN cliente c ON c.id_cliente = p.id_cliente
JOIN sucursal s ON s.id_sucursal = p.id_sucursal
JOIN estado_prestamo ep ON ep.id_estado_prestamo = p.id_estado_prestamo
WHERE ep.descripcion = 'Vigente';

DROP VIEW IF EXISTS vista_prestamos_por_empleado;
CREATE VIEW vista_prestamos_por_empleado AS
SELECT
  e.id_empleado,
  e.nombre,
  e.apellido,
  e.cargo,
  COUNT(p.id_prestamo) AS cantidad_prestamos,
  COALESCE(SUM(p.monto_original),0) AS monto_total_otorgado
FROM empleado e
LEFT JOIN prestamo p ON p.id_empleado = e.id_empleado
GROUP BY e.id_empleado, e.nombre, e.apellido, e.cargo;

DROP VIEW IF EXISTS vista_riesgo_crediticio;
CREATE VIEW vista_riesgo_crediticio AS
SELECT
  p.id_prestamo,
  c.id_cliente,
  c.nombre_completo,
  c.cuit,
  ec.fecha_evaluacion,
  ec.score,
  ec.ratio_endeudamiento,
  ec.resultado,
  COUNT(g.id_garantia) AS cantidad_garantias,
  COALESCE(SUM(g.valor_estimado),0) AS valor_garantias_estimado
FROM prestamo p
JOIN cliente c ON c.id_cliente = p.id_cliente
LEFT JOIN evaluacion_crediticia ec ON ec.id_prestamo = p.id_prestamo
LEFT JOIN garantia g ON g.id_prestamo = p.id_prestamo
GROUP BY
  p.id_prestamo, c.id_cliente, c.nombre_completo, c.cuit,
  ec.fecha_evaluacion, ec.score, ec.ratio_endeudamiento, ec.resultado;

DROP VIEW IF EXISTS vista_cuotas_pendientes;
CREATE VIEW vista_cuotas_pendientes AS
SELECT
  cp.id_cuota,
  cp.numero_cuota,
  cp.fecha_vencimiento,
  cp.importe_total,
  cp.estado_cuota,
  p.id_prestamo,
  c.id_cliente,
  c.nombre_completo,
  c.cuit
FROM cuota_prestamo cp
JOIN prestamo p ON p.id_prestamo = cp.id_prestamo
JOIN cliente c ON c.id_cliente = p.id_cliente
WHERE cp.estado_cuota = 'PENDIENTE';

-- =====================
-- FUNCIONES
-- =====================

DROP FUNCTION IF EXISTS fn_calcular_total_interes_prestamo;
DELIMITER $$
CREATE FUNCTION fn_calcular_total_interes_prestamo(p_id_prestamo INT)
RETURNS DECIMAL(15,2)
DETERMINISTIC
READS SQL DATA
BEGIN
  DECLARE v_total DECIMAL(15,2);
  SELECT COALESCE(SUM(interes),0) INTO v_total
  FROM cuota_prestamo
  WHERE id_prestamo = p_id_prestamo;
  RETURN v_total;
END$$
DELIMITER ;

DROP FUNCTION IF EXISTS fn_obtener_score_promedio_cliente;
DELIMITER $$
CREATE FUNCTION fn_obtener_score_promedio_cliente(p_id_cliente INT)
RETURNS DECIMAL(10,2)
DETERMINISTIC
READS SQL DATA
BEGIN
  DECLARE v_promedio DECIMAL(10,2);
  SELECT AVG(ec.score) INTO v_promedio
  FROM prestamo p
  JOIN evaluacion_crediticia ec ON ec.id_prestamo = p.id_prestamo
  WHERE p.id_cliente = p_id_cliente;
  RETURN COALESCE(v_promedio,0);
END$$
DELIMITER ;

DROP FUNCTION IF EXISTS fn_estado_general_prestamo;
DELIMITER $$
CREATE FUNCTION fn_estado_general_prestamo(p_id_prestamo INT)
RETURNS VARCHAR(60)
DETERMINISTIC
READS SQL DATA
BEGIN
  DECLARE v_estado VARCHAR(60);
  SELECT ep.descripcion INTO v_estado
  FROM prestamo p
  JOIN estado_prestamo ep ON ep.id_estado_prestamo = p.id_estado_prestamo
  WHERE p.id_prestamo = p_id_prestamo;
  RETURN v_estado;
END$$
DELIMITER ;

-- =====================
-- STORED PROCEDURES
-- =====================

DROP PROCEDURE IF EXISTS sp_generar_cuotas_prestamo;
DELIMITER $$
CREATE PROCEDURE sp_generar_cuotas_prestamo(
  IN p_id_prestamo INT,
  IN p_cant_cuotas INT,
  IN p_fecha_primer_vto DATE
)
BEGIN
  DECLARE v_i INT DEFAULT 1;
  DECLARE v_monto DECIMAL(15,2);
  DECLARE v_tasa DECIMAL(5,2);
  DECLARE v_capital DECIMAL(15,2);
  DECLARE v_interes DECIMAL(15,2);
  DECLARE v_importe_total DECIMAL(15,2);
  DECLARE v_fecha DATE;

  -- Trae datos del préstamo
  SELECT monto_original, tasa_interes
  INTO v_monto, v_tasa
  FROM prestamo
  WHERE id_prestamo = p_id_prestamo;

  -- Cálculos simples: capital igual por cuota, interés mensual aproximado
  SET v_capital = ROUND(v_monto / p_cant_cuotas, 2);
  SET v_interes = ROUND((v_monto * (v_tasa/100)) / 12, 2);
  SET v_importe_total = v_capital + v_interes;
  SET v_fecha = p_fecha_primer_vto;

  WHILE v_i <= p_cant_cuotas DO
    INSERT INTO cuota_prestamo
      (id_prestamo, numero_cuota, fecha_vencimiento, importe_total, capital, interes, estado_cuota)
    VALUES
      (p_id_prestamo, v_i, v_fecha, v_importe_total, v_capital, v_interes, 'PENDIENTE');

    SET v_i = v_i + 1;
    SET v_fecha = DATE_ADD(v_fecha, INTERVAL 1 MONTH);
  END WHILE;
END$$
DELIMITER ;

DROP PROCEDURE IF EXISTS sp_registrar_pago_cuota;
DELIMITER $$
CREATE PROCEDURE sp_registrar_pago_cuota(
  IN p_id_cuota INT,
  IN p_fecha_pago DATE,
  IN p_importe_pagado DECIMAL(15,2),
  IN p_interes_mora DECIMAL(15,2),
  IN p_medio_pago ENUM('CAJA','TRANSFERENCIA','DEBITO','HOME_BANKING')
)
BEGIN
  DECLARE v_total_pagado DECIMAL(15,2);
  DECLARE v_importe_cuota DECIMAL(15,2);

  INSERT INTO pago_cuota (id_cuota, fecha_pago, importe_pagado, interes_mora, medio_pago)
  VALUES (p_id_cuota, p_fecha_pago, p_importe_pagado, COALESCE(p_interes_mora,0), p_medio_pago);

  SELECT importe_total INTO v_importe_cuota
  FROM cuota_prestamo
  WHERE id_cuota = p_id_cuota;

  SELECT COALESCE(SUM(importe_pagado),0) INTO v_total_pagado
  FROM pago_cuota
  WHERE id_cuota = p_id_cuota;

  IF v_total_pagado >= v_importe_cuota THEN
    UPDATE cuota_prestamo
    SET estado_cuota = 'PAGADA'
    WHERE id_cuota = p_id_cuota;
  END IF;
END$$
DELIMITER ;

DROP PROCEDURE IF EXISTS sp_actualizar_estado_prestamo;
DELIMITER $$
CREATE PROCEDURE sp_actualizar_estado_prestamo(IN p_id_prestamo INT)
BEGIN
  DECLARE v_id_cancelado INT;
  DECLARE v_id_mora INT;
  DECLARE v_id_vigente INT;

  DECLARE v_total INT;
  DECLARE v_pagadas INT;
  DECLARE v_vencidas INT;

  SELECT id_estado_prestamo INTO v_id_cancelado FROM estado_prestamo WHERE descripcion='Cancelado' LIMIT 1;
  SELECT id_estado_prestamo INTO v_id_mora      FROM estado_prestamo WHERE descripcion='En Mora'   LIMIT 1;
  SELECT id_estado_prestamo INTO v_id_vigente   FROM estado_prestamo WHERE descripcion='Vigente'   LIMIT 1;

  SELECT COUNT(*) INTO v_total
  FROM cuota_prestamo
  WHERE id_prestamo = p_id_prestamo;

  SELECT COUNT(*) INTO v_pagadas
  FROM cuota_prestamo
  WHERE id_prestamo = p_id_prestamo AND estado_cuota='PAGADA';

  SELECT COUNT(*) INTO v_vencidas
  FROM cuota_prestamo
  WHERE id_prestamo = p_id_prestamo AND estado_cuota='VENCIDA';

  IF v_total > 0 AND v_pagadas = v_total THEN
    UPDATE prestamo SET id_estado_prestamo = v_id_cancelado WHERE id_prestamo = p_id_prestamo;
  ELSEIF v_vencidas > 0 THEN
    UPDATE prestamo SET id_estado_prestamo = v_id_mora WHERE id_prestamo = p_id_prestamo;
  ELSE
    UPDATE prestamo SET id_estado_prestamo = v_id_vigente WHERE id_prestamo = p_id_prestamo;
  END IF;
END$$
DELIMITER ;

-- =====================
-- TRIGGERS
-- =====================

DROP TRIGGER IF EXISTS trg_pago_cuota_actualiza_estado;
DELIMITER $$
CREATE TRIGGER trg_pago_cuota_actualiza_estado
AFTER INSERT ON pago_cuota
FOR EACH ROW
BEGIN
  DECLARE v_total_pagado DECIMAL(15,2);
  DECLARE v_importe_cuota DECIMAL(15,2);

  SELECT importe_total INTO v_importe_cuota
  FROM cuota_prestamo
  WHERE id_cuota = NEW.id_cuota;

  SELECT COALESCE(SUM(importe_pagado),0) INTO v_total_pagado
  FROM pago_cuota
  WHERE id_cuota = NEW.id_cuota;

  IF v_total_pagado >= v_importe_cuota THEN
    UPDATE cuota_prestamo
    SET estado_cuota = 'PAGADA'
    WHERE id_cuota = NEW.id_cuota;
  END IF;
END$$
DELIMITER ;

DROP TRIGGER IF EXISTS trg_cuotas_completas_actualiza_prestamo;
DELIMITER $$
CREATE TRIGGER trg_cuotas_completas_actualiza_prestamo
AFTER UPDATE ON cuota_prestamo
FOR EACH ROW
BEGIN
  DECLARE v_id_prestamo INT;
  SET v_id_prestamo = NEW.id_prestamo;

  -- Sólo re-evalúa cuando cambia el estado a PAGADA
  IF NEW.estado_cuota = 'PAGADA' AND OLD.estado_cuota <> 'PAGADA' THEN
    CALL sp_actualizar_estado_prestamo(v_id_prestamo);
  END IF;
END$$
DELIMITER ;

DROP TRIGGER IF EXISTS trg_prestamo_valida_evaluacion_al_activar;
DELIMITER $$
CREATE TRIGGER trg_prestamo_valida_evaluacion_al_activar
BEFORE UPDATE ON prestamo
FOR EACH ROW
BEGIN
  DECLARE v_id_vigente INT;
  DECLARE v_cnt INT;

  SELECT id_estado_prestamo INTO v_id_vigente
  FROM estado_prestamo
  WHERE descripcion='Vigente'
  LIMIT 1;

  -- Si se intenta pasar a Vigente, exigir evaluación crediticia
  IF NEW.id_estado_prestamo = v_id_vigente AND (OLD.id_estado_prestamo <> NEW.id_estado_prestamo) THEN
    SELECT COUNT(*) INTO v_cnt
    FROM evaluacion_crediticia
    WHERE id_prestamo = NEW.id_prestamo;

    IF v_cnt = 0 THEN
      SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'No se puede activar un préstamo sin evaluación crediticia asociada.';
    END IF;
  END IF;
END$$
DELIMITER ;