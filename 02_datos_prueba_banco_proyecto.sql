USE banco_proyecto;

SET FOREIGN_KEY_CHECKS = 0;

TRUNCATE TABLE pago_cuota;
TRUNCATE TABLE cuota_prestamo;
TRUNCATE TABLE garantia;
TRUNCATE TABLE evaluacion_crediticia;
TRUNCATE TABLE prestamo;
TRUNCATE TABLE empleado;
TRUNCATE TABLE cliente;
TRUNCATE TABLE sucursal;
TRUNCATE TABLE tipo_prestamo;
TRUNCATE TABLE estado_prestamo;

SET FOREIGN_KEY_CHECKS = 1;

-- =====================
-- Catálogos
-- =====================
INSERT INTO tipo_prestamo (descripcion) VALUES
('Personal'),
('Hipotecario'),
('Prendario'),
('Comercial');

INSERT INTO estado_prestamo (descripcion) VALUES
('Vigente'),
('En Mora'),
('Cancelado'),
('Refinanciado');

-- Guardar IDs de catálogo para usar luego
SET @id_tipo_personal    = (SELECT id_tipo_prestamo  FROM tipo_prestamo  WHERE descripcion='Personal'    LIMIT 1);
SET @id_tipo_hipotecario = (SELECT id_tipo_prestamo  FROM tipo_prestamo  WHERE descripcion='Hipotecario' LIMIT 1);

SET @id_estado_vigente    = (SELECT id_estado_prestamo FROM estado_prestamo WHERE descripcion='Vigente'    LIMIT 1);
SET @id_estado_mora       = (SELECT id_estado_prestamo FROM estado_prestamo WHERE descripcion='En Mora'     LIMIT 1);
SET @id_estado_cancelado  = (SELECT id_estado_prestamo FROM estado_prestamo WHERE descripcion='Cancelado'  LIMIT 1);

-- =====================
-- Sucursales
-- =====================
INSERT INTO sucursal (nombre_sucursal, direccion, ciudad, provincia, telefono) VALUES
('Sucursal Centro', 'San Martin 123', 'Villa María', 'Córdoba', '353-4000001'),
('Sucursal Norte',  'Rivadavia 456',  'Córdoba',    'Córdoba', '351-4000002');

SET @id_sucursal_centro = (SELECT id_sucursal FROM sucursal WHERE nombre_sucursal='Sucursal Centro' LIMIT 1);
SET @id_sucursal_norte  = (SELECT id_sucursal FROM sucursal WHERE nombre_sucursal='Sucursal Norte'  LIMIT 1);

-- =====================
-- Clientes
-- =====================
INSERT INTO cliente (nombre_completo, cuit, telefono, email, direccion, ciudad, provincia, segmento_cliente) VALUES
('ACME S.A.',            '30-11111111-1', '351-5000001', 'contacto@acme.com', 'Av. Siempre Viva 742', 'Córdoba', 'Córdoba', 'Gran Empresa'),
('Servicios PyME SRL',   '30-22222222-2', '353-5000002', 'info@pymesrl.com',  'Mitre 120',           'Villa María', 'Córdoba', 'PyME'),
('Comercial del Centro', '30-33333333-3', '353-5000003', 'ventas@cdc.com',    'Buenos Aires 55',     'Villa María', 'Córdoba', 'PyME');

SET @id_cliente_acme   = (SELECT id_cliente FROM cliente WHERE cuit='30-11111111-1' LIMIT 1);
SET @id_cliente_pyme   = (SELECT id_cliente FROM cliente WHERE cuit='30-22222222-2' LIMIT 1);
SET @id_cliente_centro = (SELECT id_cliente FROM cliente WHERE cuit='30-33333333-3' LIMIT 1);

-- =====================
-- Empleados
-- =====================
INSERT INTO empleado (id_sucursal, nombre, apellido, dni, cargo, fecha_ingreso, salario) VALUES
(@id_sucursal_centro, 'María',  'Gómez',   '30111222', 'Oficial de Cuenta', '2021-03-01', 1800000.00),
(@id_sucursal_centro, 'Pablo',  'Suárez',  '28999888', 'Analista Créditos', '2020-08-15', 2100000.00),
(@id_sucursal_norte,  'Lucía',  'Pérez',   '31222333', 'Caja',             '2022-05-20', 1400000.00),
(@id_sucursal_norte,  'Javier', 'Romero',  '27555444', 'Gerente',          '2019-01-10', 3200000.00);

SET @id_emp_gomez  = (SELECT id_empleado FROM empleado WHERE dni='30111222' LIMIT 1);
SET @id_emp_suarez = (SELECT id_empleado FROM empleado WHERE dni='28999888' LIMIT 1);
SET @id_emp_perez  = (SELECT id_empleado FROM empleado WHERE dni='31222333' LIMIT 1);
SET @id_emp_romero = (SELECT id_empleado FROM empleado WHERE dni='27555444' LIMIT 1);

-- =====================
-- Préstamos 
-- =====================
INSERT INTO prestamo
(id_cliente, id_empleado, id_sucursal, fecha_otorgamiento, monto_original, tasa_interes, plazo_meses, id_tipo_prestamo, id_estado_prestamo)
VALUES
(@id_cliente_pyme,   @id_emp_suarez, @id_sucursal_centro, '2025-01-10', 12000000.00, 85.00, 12, @id_tipo_personal,    @id_estado_vigente),
(@id_cliente_acme,   @id_emp_romero, @id_sucursal_norte,  '2025-02-05', 80000000.00, 60.00, 24, @id_tipo_hipotecario, @id_estado_vigente),
(@id_cliente_centro, @id_emp_gomez,  @id_sucursal_centro, '2025-03-01',  6000000.00, 95.00,  6, @id_tipo_personal,    @id_estado_vigente);

SET @id_prestamo_pyme   = (SELECT id_prestamo FROM prestamo WHERE id_cliente=@id_cliente_pyme   ORDER BY id_prestamo DESC LIMIT 1);
SET @id_prestamo_acme   = (SELECT id_prestamo FROM prestamo WHERE id_cliente=@id_cliente_acme   ORDER BY id_prestamo DESC LIMIT 1);
SET @id_prestamo_centro = (SELECT id_prestamo FROM prestamo WHERE id_cliente=@id_cliente_centro ORDER BY id_prestamo DESC LIMIT 1);

-- =====================
-- Evaluación crediticia 
-- =====================
INSERT INTO evaluacion_crediticia
(id_prestamo, fecha_evaluacion, score, ingreso_declarado, ratio_endeudamiento, resultado, observaciones)
VALUES
(@id_prestamo_pyme,   '2025-01-08', 710, 3500000.00, 0.320, 'APROBADO',     'Perfil PyME con historial adecuado.'),
(@id_prestamo_acme,   '2025-02-01', 780, 25000000.00, 0.210, 'APROBADO',    'Gran empresa con buen comportamiento crediticio.'),
(@id_prestamo_centro, '2025-02-27', 640, 1800000.00, 0.480, 'CONDICIONADO', 'Aprobar con garantía adicional.');

-- =====================
-- Garantías
-- =====================
INSERT INTO garantia (id_prestamo, tipo_garantia, descripcion, valor_estimado) VALUES
(@id_prestamo_pyme,   'FIANZA',         'Fianza solidaria de socio gerente',  8000000.00),
(@id_prestamo_acme,   'HIPOTECA',       'Hipoteca sobre inmueble industrial', 120000000.00),
(@id_prestamo_centro, 'CESION_HABERES', 'Cesión de haberes por cobranzas',     4500000.00);

-- =====================
-- Generación de cuotas 
-- =====================
-- Crea cuotas mensuales para cada préstamo (plan simple para pruebas)
CALL sp_generar_cuotas_prestamo(@id_prestamo_pyme,   12, '2025-02-10');
CALL sp_generar_cuotas_prestamo(@id_prestamo_acme,   24, '2025-03-05');
CALL sp_generar_cuotas_prestamo(@id_prestamo_centro,  6, '2025-04-01');

-- =====================
-- Pagos de cuotas 
-- =====================
-- Pagamos 2 cuotas del préstamo PyME para disparar triggers de actualización de estado de cuota
SET @id_cuota_pyme_1 = (SELECT id_cuota FROM cuota_prestamo WHERE id_prestamo=@id_prestamo_pyme AND numero_cuota=1 LIMIT 1);
SET @id_cuota_pyme_2 = (SELECT id_cuota FROM cuota_prestamo WHERE id_prestamo=@id_prestamo_pyme AND numero_cuota=2 LIMIT 1);

CALL sp_registrar_pago_cuota(@id_cuota_pyme_1, '2025-02-10', (SELECT importe_total FROM cuota_prestamo WHERE id_cuota=@id_cuota_pyme_1), 0.00, 'TRANSFERENCIA');
CALL sp_registrar_pago_cuota(@id_cuota_pyme_2, '2025-03-10', (SELECT importe_total FROM cuota_prestamo WHERE id_cuota=@id_cuota_pyme_2), 0.00, 'HOME_BANKING');

-- Ejemplo: marcar una cuota como vencida (para probar estado "En Mora" y sp_actualizar_estado_prestamo)
UPDATE cuota_prestamo
SET estado_cuota='VENCIDA'
WHERE id_prestamo=@id_prestamo_centro AND numero_cuota=1;

SELECT * FROM vista_prestamos_vigentes;


SHOW FULL TABLES
WHERE TABLE_TYPE = 'VIEW';

SELECT * FROM vista_riesgo_crediticio;

SELECT id_prestamo, id_cliente FROM prestamo LIMIT 1;

SELECT fn_estado_general_prestamo(1);
SELECT fn_calcular_total_interes_prestamo(1);
SELECT fn_obtener_score_promedio_cliente(1);