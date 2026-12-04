-- LABORATORIO 15 - BASE DE DATOS II
-- Base de datos: restaurante_db
PRAGMA foreign_keys = ON;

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
    cantidad REAL NOT NULL CHECK(cantidad > 0),
    precio_unitario REAL NOT NULL CHECK(precio_unitario >= 0),
    observacion TEXT,
    estado TEXT NOT NULL DEFAULT 'PENDIENTE' CHECK(estado IN ('PENDIENTE','EN_PREPARACION','LISTO','ENTREGADO','ANULADO')),
    FOREIGN KEY (id_pedido) REFERENCES pedido(id_pedido),
    FOREIGN KEY (id_producto) REFERENCES producto(id_producto)
);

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
    cantidad REAL NOT NULL CHECK(cantidad > 0),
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
    monto REAL NOT NULL CHECK(monto > 0),
    tipo_cambio REAL NOT NULL DEFAULT 1,
    referencia TEXT,
    FOREIGN KEY (id_venta) REFERENCES venta(id_venta)
);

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
    monto REAL NOT NULL CHECK(monto > 0),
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
    cantidad REAL NOT NULL CHECK(cantidad > 0),
    costo_unitario REAL NOT NULL,
    subtotal REAL NOT NULL,
    FOREIGN KEY (id_compra) REFERENCES compra(id_compra),
    FOREIGN KEY (id_producto) REFERENCES producto(id_producto)
);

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
    FOREIGN KEY (id_almacen_origen) REFERENCES almacen(id_almacen),
    FOREIGN KEY (id_almacen_destino) REFERENCES almacen(id_almacen),
    FOREIGN KEY (id_usuario) REFERENCES usuario(id_usuario),
    CHECK (id_almacen_origen <> id_almacen_destino)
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
    cantidad REAL NOT NULL CHECK(cantidad > 0),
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
    cantidad REAL NOT NULL CHECK(cantidad > 0),
    costo_unitario REAL NOT NULL DEFAULT 0,
    UNIQUE (id_transferencia, id_producto),
    FOREIGN KEY (id_transferencia) REFERENCES transferencia_almacen(id_transferencia),
    FOREIGN KEY (id_producto) REFERENCES producto(id_producto)
);

CREATE TABLE IF NOT EXISTS receta (
    id_receta INTEGER PRIMARY KEY AUTOINCREMENT,
    id_producto INTEGER NOT NULL UNIQUE,
    nombre TEXT NOT NULL,
    rendimiento REAL NOT NULL DEFAULT 1 CHECK(rendimiento > 0),
    porcentaje_servicio REAL NOT NULL DEFAULT 0,
    porcentaje_utilidad REAL NOT NULL DEFAULT 0,
    observacion TEXT,
    FOREIGN KEY (id_producto) REFERENCES producto(id_producto)
);

CREATE TABLE IF NOT EXISTS detalle_receta (
    id_detalle_receta INTEGER PRIMARY KEY AUTOINCREMENT,
    id_receta INTEGER NOT NULL,
    id_insumo INTEGER NOT NULL,
    cantidad REAL NOT NULL CHECK(cantidad > 0),
    costo_referencial REAL NOT NULL DEFAULT 0,
    UNIQUE (id_receta, id_insumo),
    FOREIGN KEY (id_receta) REFERENCES receta(id_receta),
    FOREIGN KEY (id_insumo) REFERENCES producto(id_producto)
);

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
    valor REAL NOT NULL CHECK(valor >= 0),
    motivo TEXT,
    FOREIGN KEY (id_venta) REFERENCES venta(id_venta),
    FOREIGN KEY (id_usuario) REFERENCES usuario(id_usuario)
);

-- VISTAS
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

-- DATOS INICIALES DE PRUEBA (MENU PERUANO)
INSERT OR IGNORE INTO cargo (id_cargo, nombre, descripcion) VALUES
(1, 'Administrador', 'Gestión general del restaurante'),
(2, 'Cajero', 'Registro de ventas y pagos'),
(3, 'Mozo', 'Atención de mesas y comandas'),
(4, 'Cocinero', 'Preparación de platos'),
(5, 'Almacén', 'Control de inventarios');

INSERT OR IGNORE INTO empleado (id_empleado, id_cargo, nombres, apellidos, dni, telefono, correo, fecha_contratacion, estado) VALUES
(1, 1, 'Carlos', 'Mendoza Ruiz', '41234567', '952111001', 'cmendoza@restaurante.pe', '2025-01-15', 'ACTIVO'),
(2, 2, 'Carmen', 'Quispe Mamani', '42345678', '952111002', 'cquispe@restaurante.pe', '2025-02-01', 'ACTIVO'),
(3, 3, 'Frank', 'Mamani Soto', '43456789', '952111003', 'fmamani@restaurante.pe', '2025-02-10', 'ACTIVO'),
(4, 3, 'Luis', 'Valdivia Cruz', '44567890', '952111004', 'lvaldivia@restaurante.pe', '2025-03-01', 'ACTIVO'),
(5, 4, 'Rosa', 'Choquehuanca', '45678901', '952111005', 'rchoque@restaurante.pe', '2025-01-20', 'ACTIVO');

INSERT OR IGNORE INTO usuario (id_usuario, id_empleado, nombre_usuario, clave_hash, estado) VALUES
(1, 1, 'admin', 'admin123', 'ACTIVO'),
(2, 2, 'carmen', '1234', 'ACTIVO'),
(3, 3, 'frank', '1234', 'ACTIVO');

INSERT OR IGNORE INTO cliente (id_cliente, nombres, apellidos, tipo_documento, numero_documento, telefono, correo, direccion) VALUES
(1, 'Cliente Varios', '', 'DNI', '00000000', '', '', 'Tacna'),
(2, 'Juan', 'Torres', 'DNI', '45678912', '999111222', 'juan@email.com', 'Av. Bolognesi 450, Tacna'),
(3, 'Maria', 'Flores', 'DNI', '45678913', '999111223', 'maria@email.com', 'Calle San Martin 210, Tacna'),
(4, 'Inversiones Tacna S.A.C.', '', 'RUC', '20101040098', '052412000', 'contacto@invtacna.pe', 'Av. Patricio Melendez 320, Tacna');

INSERT OR IGNORE INTO ambiente (id_ambiente, nombre, descripcion) VALUES
(1, 'Salon principal', 'Ambiente principal del restaurante'),
(2, 'Terraza', 'Área exterior'),
(3, 'Salon VIP', 'Área privada para eventos');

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
(1, 'Entrada', 'Platos de entrada y sopas del menú'),
(2, 'Segundo', 'Platos de fondo del menú'),
(3, 'Bebidas', 'Refrescos, gaseosas e infusiones'),
(4, 'Insumos', 'Materias primas e ingredientes de cocina');

INSERT OR IGNORE INTO unidad_medida (id_unidad, nombre, abreviatura) VALUES
(1, 'Unidad', 'und'),
(2, 'Kilogramo', 'kg'),
(3, 'Litro', 'L'),
(4, 'Gramo', 'g'),
(5, 'Mililitro', 'ml');

INSERT OR IGNORE INTO almacen (id_almacen, nombre, descripcion) VALUES
(1, 'Almacen principal', 'Almacén general del restaurante'),
(2, 'Cocina', 'Almacén de cocina');

INSERT OR IGNORE INTO producto (id_producto, id_categoria, id_unidad, codigo, codigo_compra, codigo_alterno, nombre, descripcion, tipo, precio_venta, costo_promedio, porcentaje_igv, stock_minimo, stock_maximo, controla_stock) VALUES
-- Entradas
(1, 1, 1, 'ENT001', 'CMP-001', 'ALT-001', 'Sopa de Casa', 'Sopa criolla tradicional con fideos y verduras', 'PLATO', 8.00, 3.0000, 18.00, 5, 50, 1),
(2, 1, 1, 'ENT002', 'CMP-002', 'ALT-002', 'Papa a la Huancaina', 'Papas sancochadas con crema de ají amarillo y queso', 'PLATO', 9.00, 3.5000, 18.00, 5, 50, 1),
(3, 1, 1, 'ENT003', 'CMP-003', 'ALT-003', 'Causa Rellena de Pollo', 'Masa de papa amarilla sazonada rellena con pollo', 'PLATO', 10.00, 4.0000, 18.00, 5, 40, 1),
-- Segundos
(4, 2, 1, 'SEG001', 'CMP-004', 'ALT-004', 'Arroz con Pato', 'Arroz verde al culantro acompañado de presa de pato', 'PLATO', 22.00, 9.5000, 18.00, 5, 50, 1),
(5, 2, 1, 'SEG002', 'CMP-005', 'ALT-005', 'Chicharron de Cerdo', 'Trozos de cerdo dorados con camote frito y sarza criolla', 'PLATO', 20.00, 8.5000, 18.00, 5, 50, 1),
(6, 2, 1, 'SEG003', 'CMP-006', 'ALT-006', 'Tallarin con Pollo', 'Fideos en salsa roja tradicional con presa de pollo', 'PLATO', 15.00, 6.0000, 18.00, 5, 60, 1),
(7, 2, 1, 'SEG004', 'CMP-007', 'ALT-007', 'Arroz Tapado', 'Arroz moldeado relleno de guiso de carne, huevo y aceituna', 'PLATO', 15.00, 5.8000, 18.00, 5, 60, 1),
(8, 2, 1, 'SEG005', 'CMP-008', 'ALT-008', 'Lomo Saltado', 'Trozos de carne salteados al wok con cebolla, tomate y papas fritas', 'PLATO', 24.00, 10.5000, 18.00, 5, 50, 1),
(9, 2, 1, 'SEG006', 'CMP-009', 'ALT-009', 'Aji de Gallina', 'Pechuga de gallina deshilachada en crema de ají amarillo con arroz', 'PLATO', 16.00, 6.5000, 18.00, 5, 50, 1),
-- Bebidas
(10, 3, 1, 'BEB001', 'CMP-010', 'ALT-010', 'Chicha Morada (1 Litro)', 'Jarra de chicha morada natural helada', 'BEBIDA', 10.00, 3.0000, 18.00, 10, 80, 1),
(11, 3, 1, 'BEB002', 'CMP-011', 'ALT-011', 'Inca Kola 500ml', 'Bebida gaseosa personal', 'BEBIDA', 5.00, 2.2000, 18.00, 12, 120, 1),
(12, 3, 1, 'BEB003', 'CMP-012', 'ALT-012', 'Coca Cola 500ml', 'Bebida gaseosa personal', 'BEBIDA', 5.00, 2.2000, 18.00, 12, 120, 1),
-- Insumos
(13, 4, 2, 'INS001', 'CMP-101', 'INS-001', 'Arroz Extra Costeño', 'Saco de arroz superior por kilogramo', 'INSUMO', 0.00, 4.2000, 18.00, 10, 100, 1),
(14, 4, 2, 'INS002', 'CMP-102', 'INS-002', 'Carne de Res Picada y Lomo', 'Carne fresca seleccionada por kilogramo', 'INSUMO', 0.00, 24.0000, 18.00, 5, 50, 1),
(15, 4, 2, 'INS003', 'CMP-103', 'INS-003', 'Pollo Entero Fresco', 'Pollo eviscerado por kilogramo', 'INSUMO', 0.00, 10.5000, 18.00, 10, 80, 1),
(16, 4, 2, 'INS004', 'CMP-104', 'INS-004', 'Papa Amarilla y Blanca', 'Papa seleccionada para entradas y guarniciones', 'INSUMO', 0.00, 3.2000, 18.00, 15, 120, 1);

INSERT OR IGNORE INTO receta (id_receta, id_producto, nombre, rendimiento, porcentaje_servicio, porcentaje_utilidad, observacion) VALUES
(1, 7, 'Receta Estandar Arroz Tapado', 1.000, 10.00, 35.00, 'Porción individual de menú'),
(2, 6, 'Receta Estandar Tallarin con Pollo', 1.000, 10.00, 30.00, 'Porción individual de menú'),
(3, 8, 'Receta Estandar Lomo Saltado', 1.000, 10.00, 35.00, 'Porción ejecutiva');

INSERT OR IGNORE INTO detalle_receta (id_detalle_receta, id_receta, id_insumo, cantidad, costo_referencial) VALUES
(1, 1, 13, 0.250, 4.2000),
(2, 1, 14, 0.150, 24.0000),
(3, 2, 15, 0.280, 10.5000),
(4, 3, 14, 0.250, 24.0000),
(5, 3, 16, 0.200, 3.2000);

INSERT OR IGNORE INTO proveedor (id_proveedor, razon_social, ruc, telefono, correo, direccion) VALUES
(1, 'Avicola y Carnes del Sur S.A.C.', '20512345678', '052245678', 'ventas@carnesdelsur.pe', 'Parque Industrial Mz C Lt 4, Tacna'),
(2, 'Distribuidora Abarrotes Tacna E.I.R.L.', '20487654321', '052312345', 'pedidos@abarrotestacna.pe', 'Av. Industrial 890, Tacna');

INSERT OR IGNORE INTO compra (id_compra, id_proveedor, id_usuario, fecha_compra, tipo_documento, numero_documento, subtotal, igv, total, estado) VALUES
(1, 1, 1, '2026-12-01 09:30:00', 'FACTURA', 'F001-000452', 600.00, 108.00, 708.00, 'REGISTRADA');

INSERT OR IGNORE INTO detalle_compra (id_detalle_compra, id_compra, id_producto, cantidad, costo_unitario, subtotal) VALUES
(1, 1, 14, 15.000, 24.0000, 360.00),
(2, 1, 15, 22.857, 10.5000, 240.00);

INSERT OR IGNORE INTO movimiento_inventario (id_movimiento, id_producto, id_almacen, id_usuario, fecha_movimiento, tipo, cantidad, costo_unitario, documento_referencia, observacion) VALUES
(1, 1, 2, 1, '2026-12-01 08:30:00', 'INGRESO_AJUSTE', 30.000, 3.0000, 'INV-INI-01', 'Stock inicial del día'),
(2, 2, 2, 1, '2026-12-01 08:30:00', 'INGRESO_AJUSTE', 25.000, 3.5000, 'INV-INI-01', 'Stock inicial del día'),
(3, 4, 2, 1, '2026-12-01 08:30:00', 'INGRESO_AJUSTE', 20.000, 9.5000, 'INV-INI-01', 'Stock inicial del día'),
(4, 5, 2, 1, '2026-12-01 08:30:00', 'INGRESO_AJUSTE', 20.000, 8.5000, 'INV-INI-01', 'Stock inicial del día'),
(5, 6, 2, 1, '2026-12-01 08:30:00', 'INGRESO_AJUSTE', 25.000, 6.0000, 'INV-INI-01', 'Stock inicial del día'),
(6, 7, 2, 1, '2026-12-01 08:30:00', 'INGRESO_AJUSTE', 25.000, 5.8000, 'INV-INI-01', 'Stock inicial del día'),
(7, 11, 1, 1, '2026-12-01 08:30:00', 'INGRESO_AJUSTE', 50.000, 2.2000, 'INV-INI-01', 'Stock inicial bebidas'),
(8, 13, 1, 1, '2026-12-01 09:00:00', 'INGRESO_COMPRA', 50.000, 4.2000, 'F001-000477', 'Compra a proveedor'),
(9, 14, 2, 1, '2026-12-01 09:00:00', 'INGRESO_COMPRA', 15.000, 24.0000, 'F001-000452', 'Compra a proveedor'),
(10, 15, 2, 1, '2026-12-01 09:00:00', 'INGRESO_COMPRA', 25.000, 10.5000, 'F001-000452', 'Compra a proveedor');

INSERT OR IGNORE INTO turno_caja (id_turno, id_usuario, fecha_apertura, fondo_inicial_pen, fondo_inicial_usd, estado) VALUES
(1, 2, '2026-12-04 08:00:00', 250.00, 50.00, 'ABIERTO');

INSERT OR IGNORE INTO movimiento_caja (id_movimiento_caja, id_turno, id_usuario, tipo, moneda, monto, motivo) VALUES
(1, 1, 2, 'FONDO_FIJO', 'PEN', 250.00, 'Apertura de caja turno mañana');

INSERT OR IGNORE INTO pedido (id_pedido, id_cliente, id_empleado, id_mesa, fecha_pedido, estado, observacion) VALUES
(1, 4, 3, 1, '2026-12-04 13:15:00', 'CERRADO', 'Menú ejecutivo'),
(2, 2, 4, 2, '2026-12-04 13:40:00', 'ABIERTO', 'Mesa M02 en consumo actual');

INSERT OR IGNORE INTO detalle_pedido (id_detalle_pedido, id_pedido, id_producto, cantidad, precio_unitario, observacion, estado) VALUES
(1, 1, 1, 1.000, 8.00, 'Entrada', 'ENTREGADO'),
(2, 1, 4, 1.000, 22.00, 'Segundo', 'ENTREGADO'),
(3, 1, 11, 1.000, 5.00, 'Helada', 'ENTREGADO'),
(4, 2, 6, 1.000, 15.00, 'Con crema aparte', 'EN_PREPARACION');

INSERT OR IGNORE INTO venta (id_venta, id_pedido, id_cliente, id_usuario, fecha_venta, tipo_documento, serie, numero_documento, moneda, subtotal, descuento_total, igv_total, servicio_total, total, estado, observacion) VALUES
(1, 1, 4, 2, '2026-12-04 14:05:00', 'FACTURA', 'F001', '000001', 'PEN', 29.66, 0.00, 5.34, 0.00, 35.00, 'PAGADA', 'Factura emitida');

INSERT OR IGNORE INTO detalle_venta (id_detalle_venta, id_venta, id_producto, cantidad, precio_unitario, descuento, porcentaje_igv, subtotal) VALUES
(1, 1, 1, 1.000, 8.00, 0.00, 18.00, 8.00),
(2, 1, 4, 1.000, 22.00, 0.00, 18.00, 22.00),
(3, 1, 11, 1.000, 5.00, 0.00, 18.00, 5.00);

INSERT OR IGNORE INTO pago (id_pago, id_venta, metodo_pago, moneda, monto, tipo_cambio, referencia) VALUES
(1, 1, 'EFECTIVO', 'PEN', 35.00, 1.0000, 'Pago en efectivo');

INSERT OR IGNORE INTO movimiento_inventario (id_movimiento, id_producto, id_almacen, id_usuario, fecha_movimiento, tipo, cantidad, costo_unitario, documento_referencia, observacion) VALUES
(11, 1, 2, 2, '2026-12-04 14:05:00', 'SALIDA_VENTA', 1.000, 3.0000, 'F001-000001', 'Descarga por venta'),
(12, 4, 2, 2, '2026-12-04 14:05:00', 'SALIDA_VENTA', 1.000, 9.5000, 'F001-000001', 'Descarga por venta'),
(13, 11, 1, 2, '2026-12-04 14:05:00', 'SALIDA_VENTA', 1.000, 2.2000, 'F001-000001', 'Descarga por venta');
