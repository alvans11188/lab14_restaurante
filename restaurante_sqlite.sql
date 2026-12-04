-- ============================================================
-- PROYECTO 01 - BASE DE DATOS II
-- Sistema de gestion para restaurantes (Version Portable SQLite)
-- Alineado 100% con restaurante_db (MySQL 8.0)
-- ============================================================

PRAGMA foreign_keys = ON;

-- 1. PERSONAL Y ACCESO
CREATE TABLE IF NOT EXISTS cargo (
    id_cargo INTEGER PRIMARY KEY AUTOINCREMENT,
    nombre TEXT NOT NULL UNIQUE,
    descripcion TEXT
);

CREATE TABLE IF NOT EXISTS empleado (
    id_empleado INTEGER PRIMARY KEY AUTOINCREMENT,
    id_cargo INTEGER NOT NULL,
    nombres TEXT NOT NULL,
    apellidos TEXT NOT NULL,
    dni TEXT UNIQUE,
    telefono TEXT,
    correo TEXT,
    fecha_contratacion TEXT,
    estado TEXT NOT NULL DEFAULT 'ACTIVO' CHECK(estado IN ('ACTIVO','INACTIVO')),
    FOREIGN KEY (id_cargo) REFERENCES cargo(id_cargo)
);

CREATE TABLE IF NOT EXISTS usuario (
    id_usuario INTEGER PRIMARY KEY AUTOINCREMENT,
    id_empleado INTEGER NOT NULL UNIQUE,
    nombre_usuario TEXT NOT NULL UNIQUE,
    clave_hash TEXT NOT NULL,
    estado TEXT NOT NULL DEFAULT 'ACTIVO' CHECK(estado IN ('ACTIVO','BLOQUEADO')),
    fecha_creacion TEXT NOT NULL DEFAULT (datetime('now','localtime')),
    FOREIGN KEY (id_empleado) REFERENCES empleado(id_empleado)
);

-- 2. CLIENTES Y MESAS
CREATE TABLE IF NOT EXISTS cliente (
    id_cliente INTEGER PRIMARY KEY AUTOINCREMENT,
    nombres TEXT NOT NULL,
    apellidos TEXT,
    tipo_documento TEXT DEFAULT 'DNI' CHECK(tipo_documento IN ('DNI','RUC','CE','OTRO')),
    numero_documento TEXT UNIQUE,
    telefono TEXT,
    correo TEXT,
    direccion TEXT
);

CREATE TABLE IF NOT EXISTS ambiente (
    id_ambiente INTEGER PRIMARY KEY AUTOINCREMENT,
    nombre TEXT NOT NULL UNIQUE,
    descripcion TEXT
);

CREATE TABLE IF NOT EXISTS mesa (
    id_mesa INTEGER PRIMARY KEY AUTOINCREMENT,
    id_ambiente INTEGER NOT NULL,
    numero_mesa TEXT NOT NULL,
    capacidad INTEGER NOT NULL DEFAULT 4,
    estado TEXT NOT NULL DEFAULT 'LIBRE' CHECK(estado IN ('LIBRE','OCUPADA','RESERVADA','INACTIVA')),
    UNIQUE (id_ambiente, numero_mesa),
    FOREIGN KEY (id_ambiente) REFERENCES ambiente(id_ambiente)
);

CREATE TABLE IF NOT EXISTS reserva (
    id_reserva INTEGER PRIMARY KEY AUTOINCREMENT,
    id_cliente INTEGER NOT NULL,
    id_mesa INTEGER NOT NULL,
    fecha_reserva TEXT NOT NULL,
    cantidad_personas INTEGER NOT NULL,
    estado TEXT NOT NULL DEFAULT 'PENDIENTE' CHECK(estado IN ('PENDIENTE','CONFIRMADA','ATENDIDA','CANCELADA','NO_ASISTIO')),
    observacion TEXT,
    FOREIGN KEY (id_cliente) REFERENCES cliente(id_cliente),
    FOREIGN KEY (id_mesa) REFERENCES mesa(id_mesa)
);

-- 3. CATEGORIAS, UNIDADES Y PRODUCTOS
CREATE TABLE IF NOT EXISTS categoria (
    id_categoria INTEGER PRIMARY KEY AUTOINCREMENT,
    nombre TEXT NOT NULL UNIQUE,
    descripcion TEXT
);

CREATE TABLE IF NOT EXISTS unidad_medida (
    id_unidad INTEGER PRIMARY KEY AUTOINCREMENT,
    nombre TEXT NOT NULL UNIQUE,
    abreviatura TEXT NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS producto (
    id_producto INTEGER PRIMARY KEY AUTOINCREMENT,
    id_categoria INTEGER NOT NULL,
    id_unidad INTEGER NOT NULL,
    codigo TEXT NOT NULL UNIQUE,
    codigo_compra TEXT,
    codigo_alterno TEXT,
    nombre TEXT NOT NULL,
    descripcion TEXT,
    tipo TEXT NOT NULL CHECK(tipo IN ('PLATO','BEBIDA','INSUMO','OTRO')),
    precio_venta REAL NOT NULL DEFAULT 0.00,
    costo_promedio REAL NOT NULL DEFAULT 0.0000,
    porcentaje_igv REAL NOT NULL DEFAULT 18.00,
    stock_minimo REAL NOT NULL DEFAULT 0,
    stock_maximo REAL NOT NULL DEFAULT 0,
    controla_stock INTEGER NOT NULL DEFAULT 1,
    estado TEXT NOT NULL DEFAULT 'ACTIVO' CHECK(estado IN ('ACTIVO','INACTIVO')),
    FOREIGN KEY (id_categoria) REFERENCES categoria(id_categoria),
    FOREIGN KEY (id_unidad) REFERENCES unidad_medida(id_unidad)
);

-- 4. PEDIDOS / COMANDAS
CREATE TABLE IF NOT EXISTS pedido (
    id_pedido INTEGER PRIMARY KEY AUTOINCREMENT,
    id_cliente INTEGER NULL,
    id_empleado INTEGER NOT NULL,
    id_mesa INTEGER NULL,
    fecha_pedido TEXT NOT NULL DEFAULT (datetime('now','localtime')),
    estado TEXT NOT NULL DEFAULT 'ABIERTO' CHECK(estado IN ('ABIERTO','EN_PREPARACION','LISTO','CERRADO','ANULADO','SALVADO')),
    observacion TEXT,
    fecha_salvado TEXT NULL,
    FOREIGN KEY (id_cliente) REFERENCES cliente(id_cliente),
    FOREIGN KEY (id_empleado) REFERENCES empleado(id_empleado),
    FOREIGN KEY (id_mesa) REFERENCES mesa(id_mesa)
);

CREATE TABLE IF NOT EXISTS detalle_pedido (
    id_detalle_pedido INTEGER PRIMARY KEY AUTOINCREMENT,
    id_pedido INTEGER NOT NULL,
    id_producto INTEGER NOT NULL,
    cantidad REAL NOT NULL CHECK (cantidad > 0),
    precio_unitario REAL NOT NULL CHECK (precio_unitario >= 0),
    observacion TEXT,
    estado TEXT NOT NULL DEFAULT 'PENDIENTE' CHECK(estado IN ('PENDIENTE','EN_PREPARACION','LISTO','ENTREGADO','ANULADO')),
    FOREIGN KEY (id_pedido) REFERENCES pedido(id_pedido),
    FOREIGN KEY (id_producto) REFERENCES producto(id_producto)
);

-- 5. VENTAS Y PAGOS
CREATE TABLE IF NOT EXISTS venta (
    id_venta INTEGER PRIMARY KEY AUTOINCREMENT,
    id_pedido INTEGER NOT NULL,
    id_cliente INTEGER NULL,
    id_usuario INTEGER NOT NULL,
    fecha_venta TEXT NOT NULL DEFAULT (datetime('now','localtime')),
    tipo_documento TEXT NOT NULL DEFAULT 'TICKET' CHECK(tipo_documento IN ('TICKET','BOLETA','FACTURA','PRECUENTA')),
    serie TEXT,
    numero_documento TEXT,
    moneda TEXT NOT NULL DEFAULT 'PEN' CHECK(moneda IN ('PEN','USD')),
    subtotal REAL NOT NULL DEFAULT 0,
    descuento_total REAL NOT NULL DEFAULT 0,
    igv_total REAL NOT NULL DEFAULT 0,
    servicio_total REAL NOT NULL DEFAULT 0,
    total REAL NOT NULL DEFAULT 0,
    estado TEXT NOT NULL DEFAULT 'PENDIENTE' CHECK(estado IN ('PENDIENTE','PAGADA','CREDITO','ANULADA')),
    observacion TEXT,
    UNIQUE (tipo_documento, serie, numero_documento),
    FOREIGN KEY (id_pedido) REFERENCES pedido(id_pedido),
    FOREIGN KEY (id_cliente) REFERENCES cliente(id_cliente),
    FOREIGN KEY (id_usuario) REFERENCES usuario(id_usuario)
);

CREATE TABLE IF NOT EXISTS detalle_venta (
    id_detalle_venta INTEGER PRIMARY KEY AUTOINCREMENT,
    id_venta INTEGER NOT NULL,
    id_producto INTEGER NOT NULL,
    cantidad REAL NOT NULL CHECK (cantidad > 0),
    precio_unitario REAL NOT NULL,
    descuento REAL NOT NULL DEFAULT 0,
    porcentaje_igv REAL NOT NULL DEFAULT 18,
    subtotal REAL NOT NULL,
    FOREIGN KEY (id_venta) REFERENCES venta(id_venta),
    FOREIGN KEY (id_producto) REFERENCES producto(id_producto)
);

CREATE TABLE IF NOT EXISTS pago (
    id_pago INTEGER PRIMARY KEY AUTOINCREMENT,
    id_venta INTEGER NOT NULL,
    fecha_pago TEXT NOT NULL DEFAULT (datetime('now','localtime')),
    metodo_pago TEXT NOT NULL CHECK(metodo_pago IN ('EFECTIVO','TARJETA_CREDITO','TARJETA_DEBITO','TRANSFERENCIA','OTRO')),
    moneda TEXT NOT NULL DEFAULT 'PEN' CHECK(moneda IN ('PEN','USD')),
    monto REAL NOT NULL CHECK (monto > 0),
    tipo_cambio REAL NOT NULL DEFAULT 1,
    referencia TEXT,
    FOREIGN KEY (id_venta) REFERENCES venta(id_venta)
);

-- 6. CAJA Y TURNOS (CIERRES X / Z)
CREATE TABLE IF NOT EXISTS turno_caja (
    id_turno INTEGER PRIMARY KEY AUTOINCREMENT,
    id_usuario INTEGER NOT NULL,
    fecha_apertura TEXT NOT NULL DEFAULT (datetime('now','localtime')),
    fecha_cierre TEXT NULL,
    fondo_inicial_pen REAL NOT NULL DEFAULT 0,
    fondo_inicial_usd REAL NOT NULL DEFAULT 0,
    estado TEXT NOT NULL DEFAULT 'ABIERTO' CHECK(estado IN ('ABIERTO','CERRADO')),
    FOREIGN KEY (id_usuario) REFERENCES usuario(id_usuario)
);

CREATE TABLE IF NOT EXISTS movimiento_caja (
    id_movimiento_caja INTEGER PRIMARY KEY AUTOINCREMENT,
    id_turno INTEGER NOT NULL,
    id_usuario INTEGER NOT NULL,
    fecha_movimiento TEXT NOT NULL DEFAULT (datetime('now','localtime')),
    tipo TEXT NOT NULL CHECK(tipo IN ('INGRESO','EGRESO','CASH_DROP','PAID_OUT','FONDO_FIJO')),
    moneda TEXT NOT NULL DEFAULT 'PEN' CHECK(moneda IN ('PEN','USD')),
    monto REAL NOT NULL CHECK (monto > 0),
    motivo TEXT,
    FOREIGN KEY (id_turno) REFERENCES turno_caja(id_turno),
    FOREIGN KEY (id_usuario) REFERENCES usuario(id_usuario)
);

CREATE TABLE IF NOT EXISTS cierre_caja (
    id_cierre INTEGER PRIMARY KEY AUTOINCREMENT,
    id_turno INTEGER NOT NULL,
    id_usuario INTEGER NOT NULL,
    tipo_cierre TEXT NOT NULL CHECK(tipo_cierre IN ('X','Z')),
    fecha_cierre TEXT NOT NULL DEFAULT (datetime('now','localtime')),
    total_ventas_pen REAL NOT NULL DEFAULT 0,
    total_ventas_usd REAL NOT NULL DEFAULT 0,
    total_efectivo REAL NOT NULL DEFAULT 0,
    total_tarjetas REAL NOT NULL DEFAULT 0,
    observacion TEXT,
    FOREIGN KEY (id_turno) REFERENCES turno_caja(id_turno),
    FOREIGN KEY (id_usuario) REFERENCES usuario(id_usuario)
);

-- 7. PROVEEDORES Y COMPRAS
CREATE TABLE IF NOT EXISTS proveedor (
    id_proveedor INTEGER PRIMARY KEY AUTOINCREMENT,
    razon_social TEXT NOT NULL,
    ruc TEXT UNIQUE,
    telefono TEXT,
    correo TEXT,
    direccion TEXT,
    estado TEXT NOT NULL DEFAULT 'ACTIVO' CHECK(estado IN ('ACTIVO','INACTIVO'))
);

CREATE TABLE IF NOT EXISTS compra (
    id_compra INTEGER PRIMARY KEY AUTOINCREMENT,
    id_proveedor INTEGER NOT NULL,
    id_usuario INTEGER NOT NULL,
    fecha_compra TEXT NOT NULL DEFAULT (datetime('now','localtime')),
    tipo_documento TEXT,
    numero_documento TEXT,
    subtotal REAL NOT NULL DEFAULT 0,
    igv REAL NOT NULL DEFAULT 0,
    total REAL NOT NULL DEFAULT 0,
    estado TEXT NOT NULL DEFAULT 'REGISTRADA' CHECK(estado IN ('REGISTRADA','ANULADA')),
    FOREIGN KEY (id_proveedor) REFERENCES proveedor(id_proveedor),
    FOREIGN KEY (id_usuario) REFERENCES usuario(id_usuario)
);

CREATE TABLE IF NOT EXISTS detalle_compra (
    id_detalle_compra INTEGER PRIMARY KEY AUTOINCREMENT,
    id_compra INTEGER NOT NULL,
    id_producto INTEGER NOT NULL,
    cantidad REAL NOT NULL CHECK (cantidad > 0),
    costo_unitario REAL NOT NULL,
    subtotal REAL NOT NULL,
    FOREIGN KEY (id_compra) REFERENCES compra(id_compra),
    FOREIGN KEY (id_producto) REFERENCES producto(id_producto)
);

-- 8. ALMACENES Y KARDEX
CREATE TABLE IF NOT EXISTS almacen (
    id_almacen INTEGER PRIMARY KEY AUTOINCREMENT,
    nombre TEXT NOT NULL UNIQUE,
    descripcion TEXT,
    estado TEXT NOT NULL DEFAULT 'ACTIVO' CHECK(estado IN ('ACTIVO','INACTIVO'))
);

CREATE TABLE IF NOT EXISTS transferencia_almacen (
    id_transferencia INTEGER PRIMARY KEY AUTOINCREMENT,
    id_almacen_origen INTEGER NOT NULL,
    id_almacen_destino INTEGER NOT NULL,
    id_usuario INTEGER NOT NULL,
    fecha_transferencia TEXT NOT NULL DEFAULT (datetime('now','localtime')),
    estado TEXT NOT NULL DEFAULT 'REGISTRADA' CHECK(estado IN ('REGISTRADA','ANULADA')),
    observacion TEXT,
    CHECK (id_almacen_origen <> id_almacen_destino),
    FOREIGN KEY (id_almacen_origen) REFERENCES almacen(id_almacen),
    FOREIGN KEY (id_almacen_destino) REFERENCES almacen(id_almacen),
    FOREIGN KEY (id_usuario) REFERENCES usuario(id_usuario)
);

CREATE TABLE IF NOT EXISTS movimiento_inventario (
    id_movimiento INTEGER PRIMARY KEY AUTOINCREMENT,
    id_producto INTEGER NOT NULL,
    id_almacen INTEGER NOT NULL,
    id_usuario INTEGER NOT NULL,
    fecha_movimiento TEXT NOT NULL DEFAULT (datetime('now','localtime')),
    tipo TEXT NOT NULL CHECK(tipo IN ('INGRESO_COMPRA','INGRESO_AJUSTE','INGRESO_TRANSFERENCIA',
              'SALIDA_VENTA','SALIDA_AJUSTE','SALIDA_TRANSFORMACION',
              'SALIDA_TRANSFERENCIA')),
    cantidad REAL NOT NULL CHECK (cantidad > 0),
    costo_unitario REAL NOT NULL DEFAULT 0,
    documento_referencia TEXT,
    observacion TEXT,
    FOREIGN KEY (id_producto) REFERENCES producto(id_producto),
    FOREIGN KEY (id_almacen) REFERENCES almacen(id_almacen),
    FOREIGN KEY (id_usuario) REFERENCES usuario(id_usuario)
);

CREATE TABLE IF NOT EXISTS detalle_transferencia (
    id_detalle_transferencia INTEGER PRIMARY KEY AUTOINCREMENT,
    id_transferencia INTEGER NOT NULL,
    id_producto INTEGER NOT NULL,
    cantidad REAL NOT NULL CHECK (cantidad > 0),
    costo_unitario REAL NOT NULL DEFAULT 0,
    UNIQUE (id_transferencia, id_producto),
    FOREIGN KEY (id_transferencia) REFERENCES transferencia_almacen(id_transferencia),
    FOREIGN KEY (id_producto) REFERENCES producto(id_producto)
);

-- 9. RECETAS
CREATE TABLE IF NOT EXISTS receta (
    id_receta INTEGER PRIMARY KEY AUTOINCREMENT,
    id_producto INTEGER NOT NULL UNIQUE,
    nombre TEXT NOT NULL,
    rendimiento REAL NOT NULL DEFAULT 1 CHECK (rendimiento > 0),
    porcentaje_servicio REAL NOT NULL DEFAULT 0,
    porcentaje_utilidad REAL NOT NULL DEFAULT 0,
    observacion TEXT,
    FOREIGN KEY (id_producto) REFERENCES producto(id_producto)
);

CREATE TABLE IF NOT EXISTS detalle_receta (
    id_detalle_receta INTEGER PRIMARY KEY AUTOINCREMENT,
    id_receta INTEGER NOT NULL,
    id_insumo INTEGER NOT NULL,
    cantidad REAL NOT NULL CHECK (cantidad > 0),
    costo_referencial REAL NOT NULL DEFAULT 0,
    UNIQUE (id_receta, id_insumo),
    FOREIGN KEY (id_receta) REFERENCES receta(id_receta),
    FOREIGN KEY (id_insumo) REFERENCES producto(id_producto)
);

-- 10. ANULACIONES Y DESCUENTOS
CREATE TABLE IF NOT EXISTS anulacion (
    id_anulacion INTEGER PRIMARY KEY AUTOINCREMENT,
    id_usuario INTEGER NOT NULL,
    id_pedido INTEGER NULL,
    id_venta INTEGER NULL,
    fecha_anulacion TEXT NOT NULL DEFAULT (datetime('now','localtime')),
    motivo TEXT NOT NULL,
    FOREIGN KEY (id_usuario) REFERENCES usuario(id_usuario),
    FOREIGN KEY (id_pedido) REFERENCES pedido(id_pedido),
    FOREIGN KEY (id_venta) REFERENCES venta(id_venta)
);

CREATE TABLE IF NOT EXISTS descuento (
    id_descuento INTEGER PRIMARY KEY AUTOINCREMENT,
    id_venta INTEGER NOT NULL,
    id_usuario INTEGER NOT NULL,
    fecha_descuento TEXT NOT NULL DEFAULT (datetime('now','localtime')),
    tipo TEXT NOT NULL CHECK(tipo IN ('MONTO','PORCENTAJE')),
    valor REAL NOT NULL CHECK (valor >= 0),
    motivo TEXT,
    FOREIGN KEY (id_venta) REFERENCES venta(id_venta),
    FOREIGN KEY (id_usuario) REFERENCES usuario(id_usuario)
);

-- 11. VISTAS DE APOYO (IDENTICAS A MYSQL)
CREATE VIEW IF NOT EXISTS vw_kardex AS
SELECT
    mi.id_movimiento,
    mi.fecha_movimiento,
    p.codigo,
    p.nombre AS producto,
    a.nombre AS almacen,
    mi.tipo,
    CASE WHEN mi.tipo LIKE 'INGRESO%' THEN mi.cantidad ELSE 0 END AS entrada,
    CASE WHEN mi.tipo LIKE 'SALIDA%' THEN mi.cantidad ELSE 0 END AS salida,
    mi.costo_unitario,
    mi.documento_referencia
FROM movimiento_inventario mi
JOIN producto p ON p.id_producto = mi.id_producto
JOIN almacen a ON a.id_almacen = mi.id_almacen;

CREATE VIEW IF NOT EXISTS vw_stock_actual AS
SELECT
    p.id_producto,
    p.codigo,
    p.nombre AS producto,
    a.id_almacen,
    a.nombre AS almacen,
    COALESCE(SUM(
      CASE
        WHEN mi.tipo LIKE 'INGRESO%' THEN mi.cantidad
        WHEN mi.tipo LIKE 'SALIDA%' THEN -mi.cantidad
        ELSE 0
      END
    ), 0) AS stock_actual,
    p.stock_minimo,
    p.stock_maximo
FROM producto p
CROSS JOIN almacen a
LEFT JOIN movimiento_inventario mi
  ON mi.id_producto = p.id_producto
 AND mi.id_almacen = a.id_almacen
WHERE p.controla_stock = 1
GROUP BY p.id_producto, p.codigo, p.nombre,
         a.id_almacen, a.nombre, p.stock_minimo, p.stock_maximo;

-- ============================================================
-- 12. DATOS DE PRUEBA COMPLETOS
-- ============================================================
INSERT OR IGNORE INTO cargo (id_cargo, nombre, descripcion) VALUES
(1, 'Administrador', 'Gestion general del restaurante'),
(2, 'Cajero', 'Registro de ventas y pagos'),
(3, 'Mozo', 'Atencion de mesas y comandas'),
(4, 'Cocinero', 'Preparacion de platos'),
(5, 'Almacen', 'Control de inventarios');

INSERT OR IGNORE INTO empleado (id_empleado, id_cargo, nombres, apellidos, dni, telefono, correo, fecha_contratacion, estado) VALUES
(1, 1, 'Oliver', 'Santana', '40112233', '952111222', 'admin@restaurante.pe', '2024-01-10', 'ACTIVO'),
(2, 2, 'Carmen', 'Quispe', '41223344', '952222333', 'carmen.caja@restaurante.pe', '2024-02-15', 'ACTIVO'),
(3, 3, 'Frank', 'Mamani', '42334455', '952333444', 'frank.mozo@restaurante.pe', '2024-03-01', 'ACTIVO'),
(4, 3, 'Coco', 'Chavez', '43445566', '952444555', 'coco.mozo@restaurante.pe', '2024-03-10', 'ACTIVO'),
(5, 4, 'Luis', 'Paredes', '44556677', '952555666', 'luis.cocina@restaurante.pe', '2024-01-20', 'ACTIVO');

INSERT OR IGNORE INTO usuario (id_usuario, id_empleado, nombre_usuario, clave_hash, estado) VALUES
(1, 1, 'admin', 'admin123', 'ACTIVO'),
(2, 2, 'carmen2411', 'caja123', 'ACTIVO'),
(3, 3, 'frank05', 'mozo123', 'ACTIVO');

INSERT OR IGNORE INTO cliente (id_cliente, nombres, apellidos, tipo_documento, numero_documento, telefono, correo, direccion) VALUES
(1, 'Cliente Varios', '', 'DNI', '00000000', '', '', 'Tacna'),
(2, 'Juan', 'Torres', 'DNI', '45678912', '999111222', 'juan@email.com', 'Av. Bolognesi 450, Tacna'),
(3, 'Maria', 'Flores', 'DNI', '45678913', '999111223', 'maria@email.com', 'Calle Zela 120, Tacna'),
(4, 'ZIGMA S.A.', '', 'RUC', '20101040098', '052221719', 'contacto@zigma.pe', 'Av. Larco Herrera 890');

INSERT OR IGNORE INTO ambiente (id_ambiente, nombre, descripcion) VALUES
(1, 'Salon principal', 'Ambiente principal climatizado del restaurante'),
(2, 'Terraza', 'Area exterior al aire libre'),
(3, 'Zona VIP', 'Salon privado para eventos y reservas');

INSERT OR IGNORE INTO mesa (id_mesa, id_ambiente, numero_mesa, capacidad, estado) VALUES
(1, 1, 'M01', 4, 'LIBRE'),
(2, 1, 'M02', 4, 'OCUPADA'),
(3, 1, 'M03', 2, 'LIBRE'),
(4, 1, 'M04', 6, 'RESERVADA'),
(5, 2, 'T01', 4, 'LIBRE'),
(6, 2, 'T02', 4, 'LIBRE'),
(7, 3, 'V01', 8, 'LIBRE');

INSERT OR IGNORE INTO reserva (id_reserva, id_cliente, id_mesa, fecha_reserva, cantidad_personas, estado, observacion) VALUES
(1, 2, 4, '2026-12-04 20:00:00', 5, 'CONFIRMADA', 'Cena familiar aniversario');

INSERT OR IGNORE INTO categoria (id_categoria, nombre, descripcion) VALUES
(1, 'Entradas', 'Platos de entrada y piqueos'),
(2, 'Platos de fondo', 'Platos principales y parrillas'),
(3, 'Bebidas', 'Bebidas frias, calientes y cocteles'),
(4, 'Postres', 'Postres y dulces'),
(5, 'Insumos', 'Materias primas e ingredientes');

INSERT OR IGNORE INTO unidad_medida (id_unidad, nombre, abreviatura) VALUES
(1, 'Unidad', 'und'),
(2, 'Kilogramo', 'kg'),
(3, 'Litro', 'L'),
(4, 'Gramo', 'g'),
(5, 'Mililitro', 'ml');

INSERT OR IGNORE INTO producto (id_producto, id_categoria, id_unidad, codigo, codigo_compra, nombre, descripcion, tipo, precio_venta, costo_promedio, porcentaje_igv, stock_minimo, stock_maximo, controla_stock) VALUES
(1, 2, 1, 'GR011004', 'CP001', 'Lomo Bearn 3/4', 'Lomo fino a la parrilla con salsa bearnesa', 'PLATO', 47.00, 18.5000, 18.00, 5, 50, 1),
(2, 2, 1, 'GR011018', 'CP002', 'Lomo a la Inglesa', 'Medallon de lomo con guarnicion', 'PLATO', 45.00, 17.0000, 18.00, 5, 50, 1),
(3, 1, 1, 'GR001007', 'CP003', 'Tequenos de Queso', 'Porcion de 6 tequenos con guacamole', 'PLATO', 18.00, 6.5000, 18.00, 10, 60, 1),
(4, 3, 1, 'GR014011', 'CB001', 'Campari Orange Doble', 'Coctel refrescante de Campari y naranja', 'BEBIDA', 34.00, 10.5000, 18.00, 10, 100, 1),
(5, 3, 1, 'GR014020', 'CB002', 'Coca Cola Light 500ml', 'Gaseosa personal helada', 'BEBIDA', 6.00, 2.5000, 18.00, 24, 200, 1),
(6, 3, 1, 'GR007020', 'CB003', 'Cafe con Leche', 'Taza de cafe pasado con leche fresca', 'BEBIDA', 8.50, 1.8500, 18.00, 10, 80, 1),
(7, 5, 4, 'IN200001', 'CI001', 'Cafe Tostado Molido', 'Bolsa de cafe Altomayo en gramos', 'INSUMO', 0.00, 0.0600, 18.00, 500, 5000, 1),
(8, 5, 5, 'IN100001', 'CI002', 'Leche Fresca Entera', 'Leche fresca pasteurizada en ml', 'INSUMO', 0.00, 0.0040, 18.00, 1000, 10000, 1),
(9, 5, 4, 'IN200002', 'CI003', 'Lomo Fino de Res', 'Carne limpia porcionada en gramos', 'INSUMO', 0.00, 0.0450, 18.00, 2000, 15000, 1);

INSERT OR IGNORE INTO receta (id_receta, id_producto, nombre, rendimiento, porcentaje_servicio, porcentaje_utilidad, observacion) VALUES
(1, 6, 'Receta Estandar Cafe con Leche', 1.000, 10.00, 30.00, 'Preparacion por taza de 250ml'),
(2, 1, 'Receta Estandar Lomo Bearn 3/4', 1.000, 10.00, 35.00, 'Corte de 250g de lomo fino');

INSERT OR IGNORE INTO detalle_receta (id_detalle_receta, id_receta, id_insumo, cantidad, costo_referencial) VALUES
(1, 1, 7, 15.000, 0.0600),
(2, 1, 8, 200.000, 0.0040),
(3, 2, 9, 250.000, 0.0450);

INSERT OR IGNORE INTO almacen (id_almacen, nombre, descripcion, estado) VALUES
(1, 'Almacen principal', 'Almacen general del restaurante', 'ACTIVO'),
(2, 'Cocina', 'Almacen operativo de cocina y bar', 'ACTIVO');

INSERT OR IGNORE INTO proveedor (id_proveedor, razon_social, ruc, telefono, correo, direccion) VALUES
(1, 'Distribuidora del Sur S.A.C.', '20512345678', '052412233', 'ventas@distsur.pe', 'Parque Industrial Mz C Lt 4, Tacna'),
(2, 'Carnes Selectas Peru E.I.R.L.', '20609876543', '052489900', 'pedidos@carnesselectas.pe', 'Av. Industrial 1120, Tacna');

INSERT OR IGNORE INTO compra (id_compra, id_proveedor, id_usuario, fecha_compra, tipo_documento, numero_documento, subtotal, igv, total, estado) VALUES
(1, 1, 1, '2026-12-01 09:00:00', 'FACTURA', 'F001-000477', 500.00, 90.00, 590.00, 'REGISTRADA');

INSERT OR IGNORE INTO detalle_compra (id_detalle_compra, id_compra, id_producto, cantidad, costo_unitario, subtotal) VALUES
(1, 1, 5, 100.000, 2.5000, 250.00),
(2, 1, 9, 5555.000, 0.0450, 250.00);

INSERT OR IGNORE INTO movimiento_inventario (id_movimiento, id_producto, id_almacen, id_usuario, fecha_movimiento, tipo, cantidad, costo_unitario, documento_referencia, observacion) VALUES
(1, 1, 2, 1, '2026-12-01 08:30:00', 'INGRESO_AJUSTE', 30.000, 18.5000, 'INV-INI-01', 'Stock inicial del dia'),
(2, 2, 2, 1, '2026-12-01 08:30:00', 'INGRESO_AJUSTE', 25.000, 17.0000, 'INV-INI-01', 'Stock inicial del dia'),
(3, 3, 2, 1, '2026-12-01 08:30:00', 'INGRESO_AJUSTE', 40.000, 6.5000, 'INV-INI-01', 'Stock inicial del dia'),
(4, 4, 1, 1, '2026-12-01 08:30:00', 'INGRESO_AJUSTE', 50.000, 10.5000, 'INV-INI-01', 'Stock inicial bar'),
(5, 5, 1, 1, '2026-12-01 09:00:00', 'INGRESO_COMPRA', 100.000, 2.5000, 'F001-000477', 'Compra a proveedor'),
(6, 7, 1, 1, '2026-12-01 09:00:00', 'INGRESO_COMPRA', 3000.000, 0.0600, 'F001-000477', 'Ingreso cafe en gramos'),
(7, 8, 2, 1, '2026-12-01 09:00:00', 'INGRESO_COMPRA', 8000.000, 0.0040, 'F001-000477', 'Ingreso leche en ml'),
(8, 9, 2, 1, '2026-12-01 09:00:00', 'INGRESO_COMPRA', 5555.000, 0.0450, 'F001-000477', 'Ingreso lomo fino');

INSERT OR IGNORE INTO turno_caja (id_turno, id_usuario, fecha_apertura, fondo_inicial_pen, fondo_inicial_usd, estado) VALUES
(1, 2, '2026-12-04 08:00:00', 250.00, 50.00, 'ABIERTO');

INSERT OR IGNORE INTO movimiento_caja (id_movimiento_caja, id_turno, id_usuario, tipo, moneda, monto, motivo) VALUES
(1, 1, 2, 'FONDO_FIJO', 'PEN', 250.00, 'Apertura de caja turno manana');

INSERT OR IGNORE INTO pedido (id_pedido, id_cliente, id_empleado, id_mesa, fecha_pedido, estado, observacion) VALUES
(1, 4, 3, 2, '2026-12-04 13:15:00', 'CERRADO', 'Almuerzo ejecutivo');

INSERT OR IGNORE INTO detalle_pedido (id_detalle_pedido, id_pedido, id_producto, cantidad, precio_unitario, estado) VALUES
(1, 1, 1, 2.000, 47.00, 'ENTREGADO'),
(2, 1, 5, 2.000, 6.00, 'ENTREGADO');

INSERT OR IGNORE INTO venta (id_venta, id_pedido, id_cliente, id_usuario, fecha_venta, tipo_documento, serie, numero_documento, moneda, subtotal, descuento_total, igv_total, servicio_total, total, estado) VALUES
(1, 1, 4, 2, '2026-12-04 14:10:00', 'FACTURA', 'F001', '00003373', 'PEN', 89.83, 0.00, 16.17, 0.00, 106.00, 'PAGADA');

INSERT OR IGNORE INTO detalle_venta (id_detalle_venta, id_venta, id_producto, cantidad, precio_unitario, descuento, porcentaje_igv, subtotal) VALUES
(1, 1, 1, 2.000, 47.00, 0.00, 18.00, 94.00),
(2, 1, 5, 2.000, 6.00, 0.00, 18.00, 12.00);

INSERT OR IGNORE INTO pago (id_pago, id_venta, metodo_pago, moneda, monto, tipo_cambio, referencia) VALUES
(1, 1, 'EFECTIVO', 'PEN', 106.00, 1.0000, 'Pago exacto en caja');

INSERT OR IGNORE INTO movimiento_inventario (id_movimiento, id_producto, id_almacen, id_usuario, fecha_movimiento, tipo, cantidad, costo_unitario, documento_referencia, observacion) VALUES
(9, 1, 2, 2, '2026-12-04 14:10:00', 'SALIDA_VENTA', 2.000, 18.5000, 'F001-00003373', 'Venta Factura F001-00003373'),
(10, 5, 1, 2, '2026-12-04 14:10:00', 'SALIDA_VENTA', 2.000, 2.5000, 'F001-00003373', 'Venta Factura F001-00003373');
