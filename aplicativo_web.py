import sqlite3
import os
from datetime import datetime
import pandas as pd
import streamlit as st

DB_FILE = "restaurante.db"
SQL_FILE = "restaurante_sqlite.sql"

st.set_page_config(page_title="Sistema Restaurante - BD II", page_icon="🍽️", layout="wide")

def get_conn():
    conn = sqlite3.connect(DB_FILE, check_same_thread=False)
    conn.execute("PRAGMA foreign_keys = ON;")
    return conn

def init_db():
    if not os.path.exists(DB_FILE):
        conn = get_conn()
        if os.path.exists(SQL_FILE):
            with open(SQL_FILE, "r", encoding="utf-8") as f:
                conn.executescript(f.read())
        conn.commit()
        conn.close()

init_db()

st.title("🍽️ Sistema de Gestión de Restaurante (Portable - Streamlit + SQLite)")
st.caption("Esquema relacional alineado a restaurante_db (25 tablas + vistas vw_kardex y vw_stock_actual)")

menu = st.sidebar.radio(
    "Módulos Operativos",
    [
        "1. Ambientes, Mesas y Reservas",
        "2. Comandas (Pedidos) y Facturación",
        "3. Productos, Recetas y Costos",
        "4. Compras, Almacenes y Kardex",
        "5. Caja, Turnos (X / Z) y Reportes"
    ]
)

conn = get_conn()

# ---------------------------------------------------------
# 1. AMBIENTES, MESAS Y RESERVAS
# ---------------------------------------------------------
if menu == "1. Ambientes, Mesas y Reservas":
    tab_mesas, tab_res = st.tabs(["🪑 Mapa de Mesas por Ambiente", "📅 Gestión de Reservas"])

    with tab_mesas:
        ambientes = pd.read_sql_query("SELECT * FROM ambiente", conn)
        amb_sel = st.selectbox("Seleccione Ambiente", ambientes["nombre"])
        id_amb = int(ambientes[ambientes["nombre"] == amb_sel]["id_ambiente"].values[0])

        mesas = pd.read_sql_query(
            "SELECT id_mesa, numero_mesa, capacidad, estado FROM mesa WHERE id_ambiente = ?",
            conn, params=(id_amb,)
        )

        badge = {
            "LIBRE": "🟢 LIBRE",
            "OCUPADA": "🔴 OCUPADA",
            "RESERVADA": "🔵 RESERVADA",
            "INACTIVA": "⚫ INACTIVA"
        }

        cols = st.columns(4)
        for idx, row in mesas.iterrows():
            with cols[idx % 4]:
                with st.container(border=True):
                    st.subheader(f"Mesa {row['numero_mesa']}")
                    st.write(f"**Capacidad:** {row['capacidad']} pers.")
                    st.write(f"**Estado:** {badge.get(row['estado'], row['estado'])}")
                    estados_list = ["LIBRE", "OCUPADA", "RESERVADA", "INACTIVA"]
                    nuevo_est = st.selectbox(
                        "Cambiar estado", estados_list,
                        index=estados_list.index(row["estado"]),
                        key=f"m_{row['id_mesa']}"
                    )
                    if st.button("Actualizar", key=f"bm_{row['id_mesa']}"):
                        conn.execute("UPDATE mesa SET estado = ? WHERE id_mesa = ?", (nuevo_est, int(row["id_mesa"])))
                        conn.commit()
                        st.rerun()

    with tab_res:
        st.subheader("Reservas Registradas")
        res_df = pd.read_sql_query("""
            SELECT r.id_reserva, c.nombres || ' ' || COALESCE(c.apellidos,'') AS cliente,
                   m.numero_mesa AS mesa, r.fecha_reserva, r.cantidad_personas, r.estado, r.observacion
            FROM reserva r
            JOIN cliente c ON r.id_cliente = c.id_cliente
            JOIN mesa m ON r.id_mesa = m.id_mesa
            ORDER BY r.fecha_reserva DESC
        """, conn)
        st.dataframe(res_df, use_container_width=True, hide_index=True)

        with st.expander("➕ Nueva Reserva"):
            clientes = pd.read_sql_query("SELECT id_cliente, nombres || ' ' || COALESCE(apellidos,'') AS nom FROM cliente", conn)
            mesas_all = pd.read_sql_query("SELECT id_mesa, numero_mesa FROM mesa WHERE estado != 'INACTIVA'", conn)
            c1, c2, c3 = st.columns(3)
            cli_s = c1.selectbox("Cliente", clientes["nom"])
            mesa_s = c2.selectbox("Mesa", mesas_all["numero_mesa"])
            pers = c3.number_input("Cantidad Personas", min_value=1, value=2)
            fecha_r = st.text_input("Fecha y Hora (YYYY-MM-DD HH:MM:SS)", value=datetime.now().strftime("%Y-%m-%d 20:00:00"))
            obs_r = st.text_input("Observación")
            if st.button("Registrar Reserva"):
                id_c = int(clientes[clientes["nom"] == cli_s]["id_cliente"].values[0])
                id_m = int(mesas_all[mesas_all["numero_mesa"] == mesa_s]["id_mesa"].values[0])
                conn.execute("""
                    INSERT INTO reserva (id_cliente, id_mesa, fecha_reserva, cantidad_personas, estado, observacion)
                    VALUES (?, ?, ?, ?, 'CONFIRMADA', ?)
                """, (id_c, id_m, fecha_r, pers, obs_r))
                conn.execute("UPDATE mesa SET estado = 'RESERVADA' WHERE id_mesa = ?", (id_m,))
                conn.commit()
                st.success("Reserva registrada.")
                st.rerun()

# ---------------------------------------------------------
# 2. COMANDAS (PEDIDOS) Y FACTURACIÓN
# ---------------------------------------------------------
elif menu == "2. Comandas (Pedidos) y Facturación":
    st.subheader("🧾 Toma de Pedido y Emisión de Comprobante (venta + pago)")

    turno_df = pd.read_sql_query("SELECT * FROM turno_caja WHERE estado = 'ABIERTO' ORDER BY id_turno DESC LIMIT 1", conn)
    if turno_df.empty:
        st.warning("⚠️ No existe un turno abierto en `turno_caja`. Abra un turno en el módulo 5 para poder facturar.")
        st.stop()

    id_usuario_caja = int(turno_df["id_usuario"].values[0])

    if "comanda" not in st.session_state:
        st.session_state.comanda = []

    c1, c2, c3, c4 = st.columns(4)
    tipo_doc = c1.selectbox("Tipo Documento", ["BOLETA", "FACTURA", "TICKET", "PRECUENTA"])
    mesas_df = pd.read_sql_query("SELECT id_mesa, numero_mesa FROM mesa", conn)
    mesa_sel = c2.selectbox("Mesa", mesas_df["numero_mesa"])
    mozos_df = pd.read_sql_query("""
        SELECT e.id_empleado, e.nombres || ' ' || e.apellidos AS mozo
        FROM empleado e JOIN cargo c ON e.id_cargo = c.id_cargo
        WHERE c.nombre = 'Mozo' AND e.estado = 'ACTIVO'
    """, conn)
    mozo_sel = c3.selectbox("Mozo", mozos_df["mozo"])
    clientes_df = pd.read_sql_query("SELECT id_cliente, COALESCE(numero_documento,'') || ' - ' || nombres AS cli FROM cliente", conn)
    cli_sel = c4.selectbox("Cliente", clientes_df["cli"])

    st.markdown("#### Agregar Productos al Pedido")
    prods_df = pd.read_sql_query("SELECT id_producto, codigo, nombre, precio_venta, porcentaje_igv FROM producto WHERE tipo IN ('PLATO','BEBIDA') AND estado = 'ACTIVO'", conn)
    p1, p2, p3 = st.columns([3, 1, 1])
    prod_sel = p1.selectbox("Producto", prods_df["nombre"])
    cant = p2.number_input("Cantidad", min_value=1.0, value=1.0, step=1.0)
    if p3.button("➕ Añadir", use_container_width=True):
        row_p = prods_df[prods_df["nombre"] == prod_sel].iloc[0]
        st.session_state.comanda.append({
            "id_producto": int(row_p["id_producto"]),
            "codigo": row_p["codigo"],
            "nombre": row_p["nombre"],
            "precio_unitario": float(row_p["precio_venta"]),
            "cantidad": float(cant),
            "subtotal": float(row_p["precio_venta"]) * float(cant)
        })

    if st.session_state.comanda:
        df_cmd = pd.DataFrame(st.session_state.comanda)
        st.dataframe(df_cmd[["codigo", "nombre", "precio_unitario", "cantidad", "subtotal"]], use_container_width=True, hide_index=True)

        total_bruto = df_cmd["subtotal"].sum()
        c_desc, c_serv = st.columns(2)
        descuento_tot = c_desc.number_input("Descuento Total (S/.)", min_value=0.0, max_value=float(total_bruto), value=0.0)
        servicio_tot = c_serv.number_input("Cargo por Servicio (S/.)", min_value=0.0, value=0.0)

        neto_con_igv = total_bruto - descuento_tot
        subtotal_sin_igv = round(neto_con_igv / 1.18, 2)
        igv_tot = round(neto_con_igv - subtotal_sin_igv, 2)
        total_final = round(neto_con_igv + servicio_tot, 2)

        m1, m2, m3, m4 = st.columns(4)
        m1.metric("Subtotal", f"S/. {subtotal_sin_igv:.2f}")
        m2.metric("IGV (18%)", f"S/. {igv_tot:.2f}")
        m3.metric("Servicio", f"S/. {servicio_tot:.2f}")
        m4.metric("TOTAL", f"S/. {total_final:.2f}")

        st.markdown("#### Registro de Pago (`pago`)")
        pg1, pg2, pg3, pg4 = st.columns(4)
        metodo = pg1.selectbox("Método de Pago", ["EFECTIVO", "TARJETA_CREDITO", "TARJETA_DEBITO", "TRANSFERENCIA", "OTRO"])
        moneda = pg2.selectbox("Moneda", ["PEN", "USD"])
        tc = pg3.number_input("Tipo de Cambio", min_value=1.0, value=1.0 if moneda == "PEN" else 3.75, step=0.01)
        monto_pago = pg4.number_input("Monto Recibido", min_value=0.0, value=float(total_final) if moneda == "PEN" else round(total_final / tc, 2))

        b1, b2 = st.columns(2)
        if b1.button("🗑️ Limpiar Comanda", use_container_width=True):
            st.session_state.comanda = []
            st.rerun()

        if b2.button("✅ Guardar Pedido y Emitir Venta", type="primary", use_container_width=True):
            cur = conn.cursor()
            id_mesa = int(mesas_df[mesas_df["numero_mesa"] == mesa_sel]["id_mesa"].values[0])
            id_emp = int(mozos_df[mozos_df["mozo"] == mozo_sel]["id_empleado"].values[0])
            id_cli = int(clientes_df[clientes_df["cli"] == cli_sel]["id_cliente"].values[0])
            ahora = datetime.now().strftime("%Y-%m-%d %H:%M:%S")

            # 1. Insertar en pedido y detalle_pedido
            estado_ped = "ABIERTO" if tipo_doc == "PRECUENTA" else "CERRADO"
            cur.execute("""
                INSERT INTO pedido (id_cliente, id_empleado, id_mesa, fecha_pedido, estado)
                VALUES (?, ?, ?, ?, ?)
            """, (id_cli, id_emp, id_mesa, ahora, estado_ped))
            id_pedido = cur.lastrowid

            for item in st.session_state.comanda:
                cur.execute("""
                    INSERT INTO detalle_pedido (id_pedido, id_producto, cantidad, precio_unitario, estado)
                    VALUES (?, ?, ?, ?, 'ENTREGADO')
                """, (id_pedido, item["id_producto"], item["cantidad"], item["precio_unitario"]))

            # 2. Insertar en venta y detalle_venta
            serie = "F001" if tipo_doc == "FACTURA" else ("B001" if tipo_doc == "BOLETA" else "T001")
            nro_doc = datetime.now().strftime("%H%M%S")
            estado_vta = "PENDIENTE" if tipo_doc == "PRECUENTA" else "PAGADA"

            cur.execute("""
                INSERT INTO venta (id_pedido, id_cliente, id_usuario, fecha_venta, tipo_documento, serie, numero_documento, moneda, subtotal, descuento_total, igv_total, servicio_total, total, estado)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """, (id_pedido, id_cli, id_usuario_caja, ahora, tipo_doc, serie, nro_doc, moneda, subtotal_sin_igv, descuento_tot, igv_tot, servicio_tot, total_final, estado_vta))
            id_venta = cur.lastrowid

            if descuento_tot > 0:
                cur.execute("INSERT INTO descuento (id_venta, id_usuario, tipo, valor, motivo) VALUES (?, ?, 'MONTO', ?, 'Descuento en caja')",
                            (id_venta, id_usuario_caja, descuento_tot))

            for item in st.session_state.comanda:
                cur.execute("""
                    INSERT INTO detalle_venta (id_venta, id_producto, cantidad, precio_unitario, subtotal)
                    VALUES (?, ?, ?, ?, ?)
                """, (id_venta, item["id_producto"], item["cantidad"], item["precio_unitario"], item["subtotal"]))

                # 3. Registrar SALIDA_VENTA en movimiento_inventario (alimenta vw_kardex y vw_stock_actual)
                if tipo_doc != "PRECUENTA":
                    cur.execute("""
                        INSERT INTO movimiento_inventario (id_producto, id_almacen, id_usuario, fecha_movimiento, tipo, cantidad, documento_referencia, observacion)
                        VALUES (?, 2, ?, ?, 'SALIDA_VENTA', ?, ?, 'Descarga automatica POS')
                    """, (item["id_producto"], id_usuario_caja, ahora, item["cantidad"], f"{serie}-{nro_doc}"))

            # 4. Registrar pago y actualizar estado de mesa
            if tipo_doc != "PRECUENTA" and monto_pago > 0:
                cur.execute("""
                    INSERT INTO pago (id_venta, fecha_pago, metodo_pago, moneda, monto, tipo_cambio)
                    VALUES (?, ?, ?, ?, ?, ?)
                """, (id_venta, ahora, metodo, moneda, monto_pago, tc))
                cur.execute("UPDATE mesa SET estado = 'LIBRE' WHERE id_mesa = ?", (id_mesa,))
            else:
                cur.execute("UPDATE mesa SET estado = 'OCUPADA' WHERE id_mesa = ?", (id_mesa,))

            conn.commit()
            st.session_state.comanda = []
            st.success(f"✅ {tipo_doc} {serie}-{nro_doc} registrada correctamente por S/. {total_final:.2f}")

# ---------------------------------------------------------
# 3. PRODUCTOS, RECETAS Y COSTOS
# ---------------------------------------------------------
elif menu == "3. Productos, Recetas y Costos":
    t1, t2 = st.tabs(["📦 Catálogo de Productos (`producto`)", "🍲 Recetas e Insumos (`receta` + `detalle_receta`)"])

    with t1:
        df_prod = pd.read_sql_query("""
            SELECT p.codigo, p.nombre, c.nombre AS categoria, u.abreviatura AS unidad,
                   p.tipo, p.precio_venta, p.costo_promedio, p.stock_minimo, p.estado
            FROM producto p
            JOIN categoria c ON p.id_categoria = c.id_categoria
            JOIN unidad_medida u ON p.id_unidad = u.id_unidad
        """, conn)
        st.dataframe(df_prod, use_container_width=True, hide_index=True)

        with st.expander("➕ Nuevo Producto / Insumo"):
            with st.form("form_prod"):
                c1, c2, c3 = st.columns(3)
                cod = c1.text_input("Código (ej. GR011050)")
                nom = c2.text_input("Nombre")
                tipo = c3.selectbox("Tipo", ["PLATO", "BEBIDA", "INSUMO", "OTRO"])
                cats = pd.read_sql_query("SELECT id_categoria, nombre FROM categoria", conn)
                unds = pd.read_sql_query("SELECT id_unidad, nombre FROM unidad_medida", conn)
                c4, c5, c6 = st.columns(3)
                cat_s = c4.selectbox("Categoría", cats["nombre"])
                und_s = c5.selectbox("Unidad Medida", unds["nombre"])
                pv = c6.number_input("Precio Venta (S/.)", min_value=0.0, value=20.0)
                if st.form_submit_button("Guardar Producto"):
                    id_c = int(cats[cats["nombre"] == cat_s]["id_categoria"].values[0])
                    id_u = int(unds[unds["nombre"] == und_s]["id_unidad"].values[0])
                    conn.execute("""
                        INSERT INTO producto (id_categoria, id_unidad, codigo, nombre, tipo, precio_venta)
                        VALUES (?, ?, ?, ?, ?, ?)
                    """, (id_c, id_u, cod, nom, tipo, pv))
                    conn.commit()
                    st.success("Producto registrado.")
                    st.rerun()

    with t2:
        recetas_df = pd.read_sql_query("""
            SELECT r.id_receta, p.codigo, p.nombre AS plato, r.nombre AS receta, r.rendimiento, r.porcentaje_servicio, r.porcentaje_utilidad
            FROM receta r JOIN producto p ON r.id_producto = p.id_producto
        """, conn)
        st.dataframe(recetas_df, use_container_width=True, hide_index=True)

        if not recetas_df.empty:
            rec_sel = st.selectbox("Ver insumos de la receta:", recetas_df["receta"])
            id_rec = int(recetas_df[recetas_df["receta"] == rec_sel]["id_receta"].values[0])
            det_rec = pd.read_sql_query("""
                SELECT p.codigo, p.nombre AS insumo, u.abreviatura AS unidad, dr.cantidad, dr.costo_referencial,
                       ROUND(dr.cantidad * dr.costo_referencial, 4) AS costo_total
                FROM detalle_receta dr
                JOIN producto p ON dr.id_insumo = p.id_producto
                JOIN unidad_medida u ON p.id_unidad = u.id_unidad
                WHERE dr.id_receta = ?
            """, conn, params=(id_rec,))
            st.dataframe(det_rec, use_container_width=True, hide_index=True)
            st.metric("Costo Total de Insumos", f"S/. {det_rec['costo_total'].sum():.4f}")

# ---------------------------------------------------------
# 4. COMPRAS, ALMACENES Y KARDEX
# ---------------------------------------------------------
elif menu == "4. Compras, Almacenes y Kardex":
    t_stock, t_kardex, t_mov = st.tabs(["📊 Stock Actual (`vw_stock_actual`)", "📜 Kardex (`vw_kardex`)", "➕ Registrar Movimiento"])

    with t_stock:
        st.subheader("Stock Consolidado por Almacén (Vista `vw_stock_actual`)")
        st.dataframe(pd.read_sql_query("SELECT * FROM vw_stock_actual", conn), use_container_width=True, hide_index=True)

    with t_kardex:
        st.subheader("Historial de Entradas y Salidas (Vista `vw_kardex`)")
        st.dataframe(pd.read_sql_query("SELECT * FROM vw_kardex ORDER BY id_movimiento DESC", conn), use_container_width=True, hide_index=True)

    with t_mov:
        with st.form("mov_inv"):
            prods = pd.read_sql_query("SELECT id_producto, nombre FROM producto", conn)
            alms = pd.read_sql_query("SELECT id_almacen, nombre FROM almacen", conn)
            c1, c2, c3 = st.columns(3)
            p_s = c1.selectbox("Producto", prods["nombre"])
            a_s = c2.selectbox("Almacén", alms["nombre"])
            t_s = c3.selectbox("Tipo Movimiento", ["INGRESO_COMPRA", "INGRESO_AJUSTE", "SALIDA_AJUSTE", "SALIDA_TRANSFORMACION"])
            c4, c5, c6 = st.columns(3)
            cant_m = c4.number_input("Cantidad", min_value=0.01, value=10.0)
            costo_m = c5.number_input("Costo Unitario (S/.)", min_value=0.0, value=5.0)
            doc_m = c6.text_input("Documento Referencia", value="GUIA-001")
            obs_m = st.text_input("Observación")
            if st.form_submit_button("Registrar en Kardex"):
                id_p = int(prods[prods["nombre"] == p_s]["id_producto"].values[0])
                id_a = int(alms[alms["nombre"] == a_s]["id_almacen"].values[0])
                conn.execute("""
                    INSERT INTO movimiento_inventario (id_producto, id_almacen, id_usuario, tipo, cantidad, costo_unitario, documento_referencia, observacion)
                    VALUES (?, ?, 1, ?, ?, ?, ?, ?)
                """, (id_p, id_a, t_s, cant_m, costo_m, doc_m, obs_m))
                conn.commit()
                st.success("Movimiento registrado en `movimiento_inventario`.")
                st.rerun()

# ---------------------------------------------------------
# 5. CAJA, TURNOS (X / Z) Y REPORTES
# ---------------------------------------------------------
elif menu == "5. Caja, Turnos (X / Z) y Reportes":
    st.subheader("💰 Control de Turnos, Cierres X/Z y Registro de Ventas")

    turno = pd.read_sql_query("SELECT * FROM turno_caja WHERE estado = 'ABIERTO' ORDER BY id_turno DESC LIMIT 1", conn)

    if not turno.empty:
        id_t = int(turno["id_turno"].values[0])
        st.success(f"Turno Activo #{id_t} | Apertura: {turno['fecha_apertura'].values[0]} | Fondo Inicial: S/. {turno['fondo_inicial_pen'].values[0]:.2f}")

        ventas_df = pd.read_sql_query("""
            SELECT v.id_venta, v.tipo_documento, v.serie || '-' || v.numero_documento AS comprobante,
                   v.fecha_venta, COALESCE(c.nombres,'Cliente Varios') AS cliente, v.subtotal, v.igv_total, v.total, v.estado
            FROM venta v
            LEFT JOIN cliente c ON v.id_cliente = c.id_cliente
            WHERE v.estado = 'PAGADA'
            ORDER BY v.id_venta DESC
        """, conn)

        pagos_df = pd.read_sql_query("SELECT metodo_pago, moneda, SUM(monto) AS total FROM pago GROUP BY metodo_pago, moneda", conn)

        c1, c2 = st.columns(2)
        with c1:
            st.markdown("#### Resumen de Ventas por Documento")
            if not ventas_df.empty:
                st.dataframe(ventas_df.groupby("tipo_documento")["total"].agg(["count", "sum"]).reset_index(), use_container_width=True, hide_index=True)
        with c2:
            st.markdown("#### Arqueo por Método de Pago")
            st.dataframe(pagos_df, use_container_width=True, hide_index=True)

        st.markdown("#### Registro Detallado de Ventas")
        st.dataframe(ventas_df, use_container_width=True, hide_index=True)

        col_x, col_z = st.columns(2)
        if col_x.button("📄 Emitir Cierre Parcial (X)", use_container_width=True):
            tot_pen = float(ventas_df["total"].sum()) if not ventas_df.empty else 0.0
            conn.execute("""
                INSERT INTO cierre_caja (id_turno, id_usuario, tipo_cierre, total_ventas_pen, observacion)
                VALUES (?, 2, 'X', ?, 'Corte parcial de turno')
            """, (id_t, tot_pen))
            conn.commit()
            st.info(f"Cierre X registrado en `cierre_caja` por S/. {tot_pen:.2f}")

        if col_z.button("🔒 Ejecutar Cierre Total (Z) y Cerrar Turno", type="primary", use_container_width=True):
            tot_pen = float(ventas_df["total"].sum()) if not ventas_df.empty else 0.0
            ahora = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
            conn.execute("""
                INSERT INTO cierre_caja (id_turno, id_usuario, tipo_cierre, fecha_cierre, total_ventas_pen, observacion)
                VALUES (?, 2, 'Z', ?, ?, 'Cierre final del dia')
            """, (id_t, ahora, tot_pen))
            conn.execute("UPDATE turno_caja SET estado = 'CERRADO', fecha_cierre = ? WHERE id_turno = ?", (ahora, id_t))
            conn.commit()
            st.success("Cierre Z ejecutado y turno cerrado.")
            st.rerun()
    else:
        st.warning("No hay turno abierto actualmente.")
        with st.form("abrir_t"):
            f_pen = st.number_input("Fondo Inicial Soles (PEN)", min_value=0.0, value=250.0)
            f_usd = st.number_input("Fondo Inicial Dólares (USD)", min_value=0.0, value=50.0)
            if st.form_submit_button("Abrir Turno de Caja"):
                conn.execute("INSERT INTO turno_caja (id_usuario, fondo_inicial_pen, fondo_inicial_usd, estado) VALUES (2, ?, ?, 'ABIERTO')", (f_pen, f_usd))
                conn.commit()
                st.rerun()