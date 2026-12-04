import sqlite3
import os
from datetime import datetime
import pandas as pd
import streamlit as st

DB_FILE = "restaurante_db.sqlite"
SQL_FILE = "restaurante_sqlite.sql"

st.set_page_config(
    page_title="Sistema de Gestión de Restaurante",
    layout="wide"
)

def get_conn():
    conn = sqlite3.connect(DB_FILE, check_same_thread=False)
    conn.execute("PRAGMA foreign_keys = ON;")
    return conn

def init_db():
    needs_rebuild = not os.path.exists(DB_FILE)
    if not needs_rebuild:
        try:
            conn = get_conn()
            cur = conn.execute("SELECT COUNT(*) FROM producto WHERE nombre LIKE '%Campari%'")
            if cur.fetchone()[0] > 0:
                needs_rebuild = True
            conn.close()
        except Exception:
            needs_rebuild = True

    if needs_rebuild:
        if os.path.exists(DB_FILE):
            os.remove(DB_FILE)
        conn = get_conn()
        if os.path.exists(SQL_FILE):
            with open(SQL_FILE, "r", encoding="utf-8") as f:
                conn.executescript(f.read())
        conn.commit()
        conn.close()

init_db()

def formatear_texto_codigo(valor):
    if not isinstance(valor, str):
        return valor
    mapa = {
        "INGRESO_COMPRA": "Ingreso por Compra",
        "INGRESO_AJUSTE": "Ingreso por Ajuste",
        "INGRESO_TRANSFERENCIA": "Ingreso por Transferencia",
        "SALIDA_VENTA": "Salida por Venta",
        "SALIDA_AJUSTE": "Salida por Ajuste",
        "SALIDA_TRANSFORMACION": "Salida por Transformación",
        "SALIDA_TRANSFERENCIA": "Salida por Transferencia",
        "TARJETA_CREDITO": "Tarjeta de Crédito",
        "TARJETA_DEBITO": "Tarjeta de Débito",
        "EFECTIVO": "Efectivo",
        "TRANSFERENCIA": "Transferencia",
        "PAGADA": "Pagada",
        "PENDIENTE": "Pendiente",
        "ANULADA": "Anulada",
        "CONFIRMADA": "Confirmada",
        "ATENDIDA": "Atendida",
        "CANCELADA": "Cancelada",
        "NO_ASISTIO": "No asistió",
        "ACTIVO": "Activo",
        "INACTIVO": "Inactivo",
        "PLATO": "Plato",
        "BEBIDA": "Bebida",
        "INSUMO": "Insumo",
        "OTRO": "Otro"
    }
    return mapa.get(valor, valor.replace("_", " ").title())

def mostrar_comprobante_ticket(conn, id_venta):
    vta = pd.read_sql_query("""
        SELECT v.id_venta, v.tipo_documento, v.serie, v.numero_documento, v.fecha_venta,
               v.subtotal, v.descuento_total, v.igv_total, v.total, v.estado,
               c.nombres || ' ' || COALESCE(c.apellidos,'') AS cliente,
               c.tipo_documento AS cli_tdoc, c.numero_documento AS cli_ndoc,
               COALESCE(c.direccion, 'Tacna') AS cli_dir,
               m.numero_mesa AS mesa,
               e.nombres || ' ' || e.apellidos AS mozo,
               u.nombre_usuario AS cajero
        FROM venta v
        LEFT JOIN cliente c ON v.id_cliente = c.id_cliente
        LEFT JOIN pedido p ON v.id_pedido = p.id_pedido
        LEFT JOIN mesa m ON p.id_mesa = m.id_mesa
        LEFT JOIN empleado e ON p.id_empleado = e.id_empleado
        LEFT JOIN usuario u ON v.id_usuario = u.id_usuario
        WHERE v.id_venta = ?
    """, conn, params=(int(id_venta),))

    if vta.empty:
        return

    row = vta.iloc[0]
    items = pd.read_sql_query("""
        SELECT pr.nombre, dv.cantidad, dv.precio_unitario, dv.subtotal
        FROM detalle_venta dv
        JOIN producto pr ON dv.id_producto = pr.id_producto
        WHERE dv.id_venta = ?
    """, conn, params=(int(id_venta),))

    pagos = pd.read_sql_query("""
        SELECT metodo_pago, moneda, monto, tipo_cambio
        FROM pago
        WHERE id_venta = ?
    """, conn, params=(int(id_venta),))

    filas_items_html = ""
    total_articulos = 0
    for _, it in items.iterrows():
        cant_int = int(it["cantidad"])
        total_articulos += cant_int
        filas_items_html += (
            f"<tr>"
            f"<td style='text-align:left; padding:2px 0;'>{it['nombre']}</td>"
            f"<td style='text-align:center; padding:2px 4px;'>({cant_int})</td>"
            f"<td style='text-align:right; padding:2px 0;'>{float(it['subtotal']):.2f}</td>"
            f"</tr>"
        )

    filas_pagos_html = ""
    tc_usado = 3.75
    if not pagos.empty:
        for _, pg in pagos.iterrows():
            mp = formatear_texto_codigo(pg["metodo_pago"]).upper()
            simbolo = "S/." if pg["moneda"] == "PEN" else "US$"
            if float(pg["tipo_cambio"]) > 1:
                tc_usado = float(pg["tipo_cambio"])
            filas_pagos_html += (
                f"<div style='display:flex; justify-content:space-between;'>"
                f"<span>{mp}</span><span>{simbolo} {float(pg['monto']):.2f}</span>"
                f"</div>"
            )
    else:
        filas_pagos_html = "<div style='text-align:center;'>PENDIENTE DE CANCELACION</div>"

    es_precuenta = row["tipo_documento"] == "PRECUENTA"
    titulo_doc = "PRE-CUENTA" if es_precuenta else f"{row['tipo_documento']} DE VENTA"

    bloque_cliente = f"""
        <div style='margin:6px 0; border-top:1px dashed #333; padding-top:6px;'>
            <div><strong>NOMBRE/R.S.:</strong> {row['cliente']}</div>
            <div><strong>{row['cli_tdoc'] or 'DOC'}:</strong> {row['cli_ndoc'] or '00000000'}</div>
            <div><strong>DIRECCION:</strong> {row['cli_dir']}</div>
        </div>
    """

    bloque_impuestos = ""
    if not es_precuenta:
        bloque_impuestos = f"""
            <div style='display:flex; justify-content:space-between;'>
                <span>****VALOR VTA. S/.</span><span>{float(row['subtotal']):.2f}</span>
            </div>
            <div style='display:flex; justify-content:space-between;'>
                <span>DESCUENTO S/.</span><span>{float(row['descuento_total']):.2f}</span>
            </div>
            <div style='display:flex; justify-content:space-between;'>
                <span>I.G.V. 18%:</span><span>{float(row['igv_total']):.2f}</span>
            </div>
        """

    pie_legal = (
        "<div style='margin-top:8px; font-weight:bold; text-align:center;'>SOLO CONTROL INTERNO<br>NO VALIDO COMO COMPROBANTE DE PAGO</div>"
        if es_precuenta
        else "<div style='margin-top:8px; text-align:center;'>Gracias por su Preferencia<br>Representación impresa del comprobante</div>"
    )

    html_ticket = f"""
    <div style="
        max-width: 380px;
        margin: 12px auto;
        background-color: #ffffff;
        color: #111111;
        font-family: 'Courier New', Courier, monospace;
        font-size: 13px;
        padding: 18px 20px;
        border: 1px solid #cccccc;
        box-shadow: 0 4px 12px rgba(0,0,0,0.25);
        line-height: 1.35;
    ">
        <div style="text-align:center; font-weight:bold; font-size:15px;">RESTAURANTE CRIOLLO TACNA</div>
        <div style="text-align:center;">INVERSIONES TACNA S.A.C.</div>
        <div style="text-align:center;">AV. BOLOGNESI 450 - TACNA</div>
        <div style="text-align:center;">TELEF: 052-412000</div>
        <div style="text-align:center;">RUC: 20101040098</div>
        <div style="text-align:center; font-size:11px;">Aut. SUNAT: 0023845017465</div>
        <div style="text-align:center; font-size:11px; margin-bottom:6px;">Maq. Regist. No: FFGF001669</div>

        <div style="border-top:1px dashed #333; padding-top:6px; display:flex; justify-content:space-between;">
            <span><strong>{titulo_doc}</strong></span>
            <span><strong>{row['serie']}-{row['numero_documento']}</strong></span>
        </div>
        <div>FECHA: {row['fecha_venta']}</div>

        {bloque_cliente}

        <table style="width:100%; border-collapse:collapse; border-top:1px dashed #333; border-bottom:1px dashed #333; margin:6px 0;">
            <thead>
                <tr style="border-bottom:1px dashed #333;">
                    <th style="text-align:left; padding:3px 0;">DESCRIPCION</th>
                    <th style="text-align:center; padding:3px 4px;">CANT</th>
                    <th style="text-align:right; padding:3px 0;">TOTAL</th>
                </tr>
            </thead>
            <tbody>
                {filas_items_html}
            </tbody>
        </table>

        {bloque_impuestos}
        <div style="display:flex; justify-content:space-between; font-weight:bold; font-size:14px; margin-top:4px; border-top:1px dashed #333; padding-top:4px;">
            <span>****TOTAL S/.:</span><span>{float(row['total']):.2f}</span>
        </div>

        <div style="margin-top:6px; border-top:1px dashed #333; padding-top:6px;">
            {filas_pagos_html}
            <div style="display:flex; justify-content:space-between; margin-top:4px;">
                <span>Artic: {total_articulos}</span>
                <span>TC: {tc_usado:.3f}</span>
            </div>
            <div>Mozo: {row['mozo'] or 'N/A'}</div>
            <div>USUARIO: {str(row['cajero']).upper()}</div>
            <div>Mesa No: {row['mesa'] or 'N/A'}</div>
        </div>

        {pie_legal}
    </div>
    """
    st.markdown(html_ticket, unsafe_allow_html=True)

st.title("Sistema de Gestión de Restaurante")
st.caption("Plataforma operativa para control de salón, facturación, recetas e inventarios")

menu = st.sidebar.radio(
    "Módulos Operativos",
    [
        "1. Ambientes, Mesas y Reservas",
        "2. Pedidos y Facturación",
        "3. Productos, Recetas y Costos",
        "4. Compras, Almacenes y Kardex",
        "5. Caja, Turnos (X / Z) y Reportes"
    ]
)

conn = get_conn()

# ---------------------------------------------------------
# MÓDULO 1: AMBIENTES, MESAS Y RESERVAS
# ---------------------------------------------------------
if menu == "1. Ambientes, Mesas y Reservas":
    t1, t2 = st.tabs(["Mapa de Mesas por Ambiente", "Gestión de Reservas"])

    with t1:
        ambientes = pd.read_sql_query("SELECT * FROM ambiente", conn)
        amb_sel = st.selectbox("Seleccione Ambiente", ambientes["nombre"])
        id_amb = int(ambientes[ambientes["nombre"] == amb_sel]["id_ambiente"].values[0])

        mesas = pd.read_sql_query(
            "SELECT id_mesa, numero_mesa, capacidad, estado FROM mesa WHERE id_ambiente = ?",
            conn, params=(id_amb,)
        )

        cols = st.columns(4)
        for idx, row in mesas.iterrows():
            with cols[idx % 4]:
                with st.container(border=True):
                    st.markdown(f"### Mesa {row['numero_mesa']}")
                    st.write(f"**Capacidad:** {row['capacidad']} personas")
                    st.write(f"**Estado actual:** {row['estado']}")
                    nuevo_est = st.selectbox(
                        "Cambiar estado",
                        ["LIBRE", "OCUPADA", "RESERVADA", "INACTIVA"],
                        index=["LIBRE", "OCUPADA", "RESERVADA", "INACTIVA"].index(row["estado"]),
                        key=f"m_{row['id_mesa']}"
                    )
                    if st.button("Actualizar", key=f"btn_m_{row['id_mesa']}"):
                        conn.execute("UPDATE mesa SET estado = ? WHERE id_mesa = ?", (nuevo_est, int(row["id_mesa"])))
                        conn.commit()
                        st.rerun()

    with t2:
        st.subheader("Registrar Nueva Reserva")
        with st.form("form_nueva_reserva"):
            clientes_r = pd.read_sql_query(
                "SELECT id_cliente, numero_documento || ' - ' || nombres || ' ' || COALESCE(apellidos,'') AS cli FROM cliente",
                conn
            )
            mesas_r = pd.read_sql_query(
                "SELECT m.id_mesa, a.nombre || ' - Mesa ' || m.numero_mesa || ' (Cap. ' || m.capacidad || ')' AS mesa_lbl FROM mesa m JOIN ambiente a ON m.id_ambiente = a.id_ambiente WHERE m.estado = 'LIBRE'",
                conn
            )
            c1, c2 = st.columns(2)
            cli_r = c1.selectbox("Cliente", clientes_r["cli"])
            mesa_r = c2.selectbox("Mesa Disponible", mesas_r["mesa_lbl"] if not mesas_r.empty else ["Sin mesas libres"])

            c3, c4, c5 = st.columns(3)
            fecha_r = c3.date_input("Fecha de Reserva")
            hora_r = c4.time_input("Hora de Reserva")
            pers_r = c5.number_input("Cantidad de Personas", min_value=1, max_value=20, value=2)
            obs_r = st.text_input("Observación (ejemplo: Cumpleaños, ventana)")

            if st.form_submit_button("Guardar Reserva"):
                if not mesas_r.empty:
                    id_cli_r = int(clientes_r[clientes_r["cli"] == cli_r]["id_cliente"].values[0])
                    id_mesa_r = int(mesas_r[mesas_r["mesa_lbl"] == mesa_r]["id_mesa"].values[0])
                    fecha_hora_r = f"{fecha_r} {hora_r.strftime('%H:%M:%S')}"
                    conn.execute("""
                        INSERT INTO reserva (id_cliente, id_mesa, fecha_reserva, cantidad_personas, estado, observacion)
                        VALUES (?, ?, ?, ?, 'CONFIRMADA', ?)
                    """, (id_cli_r, id_mesa_r, fecha_hora_r, int(pers_r), obs_r))
                    conn.execute("UPDATE mesa SET estado = 'RESERVADA' WHERE id_mesa = ?", (id_mesa_r,))
                    conn.commit()
                    st.success("Reserva registrada y mesa actualizada a RESERVADA.")
                    st.rerun()

        st.subheader("Reservas Registradas")
        res_df = pd.read_sql_query("""
            SELECT r.id_reserva, c.nombres || ' ' || COALESCE(c.apellidos,'') AS cliente,
                   a.nombre AS ambiente, m.numero_mesa AS mesa, r.fecha_reserva,
                   r.cantidad_personas, r.estado, r.observacion
            FROM reserva r
            JOIN cliente c ON r.id_cliente = c.id_cliente
            JOIN mesa m ON r.id_mesa = m.id_mesa
            JOIN ambiente a ON m.id_ambiente = a.id_ambiente
            ORDER BY r.fecha_reserva DESC
        """, conn)
        if not res_df.empty:
            res_df["estado"] = res_df["estado"].apply(formatear_texto_codigo)
            res_df.columns = [
                "ID Reserva", "Cliente", "Ambiente", "Mesa",
                "Fecha y Hora", "Cantidad de Personas", "Estado", "Observación"
            ]
        st.dataframe(res_df, use_container_width=True, hide_index=True)

# ---------------------------------------------------------
# MÓDULO 2: PEDIDOS Y FACTURACIÓN
# ---------------------------------------------------------
elif menu == "2. Pedidos y Facturación":
    st.subheader("Registro y Emisión de Comprobantes")
    st.caption(
        "Pedido: orden de pedido que el mozo registra para una mesa específica "
        "(Salón Principal: M01-M04, Terraza: T01-T02, Salón VIP: V01) para su preparación en cocina y cobro en caja."
    )

    turno_df = pd.read_sql_query("SELECT * FROM turno_caja WHERE estado = 'ABIERTO' ORDER BY id_turno DESC LIMIT 1", conn)
    if turno_df.empty:
        st.warning("No hay un turno de caja abierto. Abra un turno para registrar y emitir comprobantes.")
        usuarios_df = pd.read_sql_query("SELECT u.id_usuario, u.nombre_usuario FROM usuario u WHERE u.estado = 'ACTIVO'", conn)
        u_sel = st.selectbox("Usuario Cajero", usuarios_df["nombre_usuario"])
        f_pen = st.number_input("Fondo Inicial en Soles (S/.)", min_value=0.0, value=250.0)
        f_usd = st.number_input("Fondo Inicial en Dólares (US$)", min_value=0.0, value=50.0)
        if st.button("Abrir Turno de Caja"):
            id_u = int(usuarios_df[usuarios_df["nombre_usuario"] == u_sel]["id_usuario"].values[0])
            cur = conn.cursor()
            cur.execute("INSERT INTO turno_caja (id_usuario, fondo_inicial_pen, fondo_inicial_usd, estado) VALUES (?, ?, ?, 'ABIERTO')", (id_u, f_pen, f_usd))
            id_t = cur.lastrowid
            cur.execute("INSERT INTO movimiento_caja (id_turno, id_usuario, tipo, moneda, monto, motivo) VALUES (?, ?, 'FONDO_FIJO', 'PEN', ?, 'Apertura de caja')", (id_t, id_u, f_pen))
            conn.commit()
            st.success("Turno de caja abierto correctamente.")
            st.rerun()
    else:
        id_turno = int(turno_df["id_turno"].values[0])
        st.info(f"Turno de Caja Activo: Nro. {id_turno} | Fecha de apertura: {turno_df['fecha_apertura'].values[0]}")

        if "comanda" not in st.session_state:
            st.session_state.comanda = []

        c1, c2, c3, c4 = st.columns(4)
        tipo_doc = c1.selectbox("Tipo de Comprobante", ["BOLETA", "FACTURA", "TICKET", "PRECUENTA"])
        mesas_df = pd.read_sql_query(
            "SELECT m.id_mesa, a.nombre || ' - Mesa ' || m.numero_mesa AS etiqueta FROM mesa m JOIN ambiente a ON m.id_ambiente = a.id_ambiente ORDER BY m.id_mesa",
            conn
        )
        mesa_sel = c2.selectbox("Ubicación / Mesa", mesas_df["etiqueta"])
        mozos_df = pd.read_sql_query(
            "SELECT e.id_empleado, e.nombres || ' ' || e.apellidos AS mozo FROM empleado e JOIN cargo c ON e.id_cargo = c.id_cargo WHERE c.nombre = 'Mozo'",
            conn
        )
        mozo_sel = c3.selectbox("Mozo Asignado", mozos_df["mozo"])
        clientes_df = pd.read_sql_query(
            "SELECT id_cliente, numero_documento || ' - ' || nombres || ' ' || COALESCE(apellidos,'') AS cli FROM cliente",
            conn
        )
        cli_sel = c4.selectbox("Cliente", clientes_df["cli"])

        with st.expander("Registrar Nuevo Cliente"):
            nc1, nc2, nc3, nc4 = st.columns(4)
            tdoc = nc1.selectbox("Tipo de Documento", ["DNI", "RUC", "CE", "OTRO"])
            ndoc = nc2.text_input("Número de Documento")
            nnom = nc3.text_input("Nombres")
            nape = nc4.text_input("Apellidos (opcional)")
            ndir = st.text_input("Dirección")
            if st.button("Guardar Cliente"):
                if ndoc and nnom:
                    conn.execute(
                        "INSERT OR IGNORE INTO cliente (nombres, apellidos, tipo_documento, numero_documento, direccion) VALUES (?, ?, ?, ?, ?)",
                        (nnom, nape, tdoc, ndoc, ndir)
                    )
                    conn.commit()
                    st.success("Cliente registrado correctamente.")
                    st.rerun()

        st.markdown("#### Agregar Platos y Bebidas al menú")
        prods_df = pd.read_sql_query("""
            SELECT p.id_producto, p.codigo, p.nombre, p.precio_venta, c.nombre AS categoria
            FROM producto p
            JOIN categoria c ON p.id_categoria = c.id_categoria
            WHERE p.tipo IN ('PLATO','BEBIDA') AND p.estado = 'ACTIVO'
            ORDER BY c.id_categoria, p.nombre
        """, conn)

        f1, f2, f3, f4 = st.columns([1.5, 2.5, 1, 1])
        cats_disponibles = ["Todas"] + prods_df["categoria"].unique().tolist()
        cat_filtro = f1.selectbox("Tipo de Plato", cats_disponibles)

        if cat_filtro != "Todas":
            prods_filtrados = prods_df[prods_df["categoria"] == cat_filtro]
        else:
            prods_filtrados = prods_df

        prod_sel = f2.selectbox("Plato o Bebida", prods_filtrados["nombre"])
        cant = f3.number_input("Cantidad", min_value=1, value=1)
        f4.write("")
        f4.write("")
        if f4.button("Añadir a pedido", use_container_width=True):
            row_p = prods_filtrados[prods_filtrados["nombre"] == prod_sel].iloc[0]
            st.session_state.comanda.append({
                "id_producto": int(row_p["id_producto"]),
                "codigo": row_p["codigo"],
                "categoria": row_p["categoria"],
                "nombre": row_p["nombre"],
                "precio_unitario": float(row_p["precio_venta"]),
                "cantidad": float(cant),
                "subtotal": float(row_p["precio_venta"]) * float(cant)
            })

        if st.session_state.comanda:
            df_cmd = pd.DataFrame(st.session_state.comanda)
            df_vista = df_cmd[["codigo", "categoria", "nombre", "precio_unitario", "cantidad", "subtotal"]].copy()
            df_vista.columns = ["Código", "Categoría", "Producto", "Precio Unitario (S/.)", "Cantidad", "Subtotal (S/.)"]
            st.dataframe(df_vista, use_container_width=True, hide_index=True)

            if st.button("Limpiar pedido"):
                st.session_state.comanda = []
                st.rerun()

            bruto = df_cmd["subtotal"].sum()
            dcto = st.number_input("Descuento Total (S/.)", min_value=0.0, max_value=float(bruto), value=0.0)
            total_neto = bruto - dcto
            sub_sin_igv = round(total_neto / 1.18, 2)
            igv_calc = round(total_neto - sub_sin_igv, 2)

            m1, m2, m3 = st.columns(3)
            m1.metric("Subtotal (Valor Venta)", f"S/. {sub_sin_igv:.2f}")
            m2.metric("IGV (18%)", f"S/. {igv_calc:.2f}")
            m3.metric("Total a Pagar", f"S/. {total_neto:.2f}")

            st.markdown("#### Modalidad de Pago")
            pg1, pg2, pg3 = st.columns(3)
            pago_ef = pg1.number_input("Efectivo en Soles (S/.)", min_value=0.0, value=float(total_neto) if tipo_doc != "PRECUENTA" else 0.0)
            pago_tc = pg2.number_input("Tarjeta Crédito o Débito (S/.)", min_value=0.0, value=0.0)
            pago_usd = pg3.number_input("Efectivo en Dólares (US$)", min_value=0.0, value=0.0)
            tc_usd = 3.75
            total_pagado = pago_ef + pago_tc + (pago_usd * tc_usd)
            vuelto = max(0.0, total_pagado - total_neto)
            st.write(f"**Total Pagado Equivalente:** S/. {total_pagado:.2f} | **Vuelto:** S/. {vuelto:.2f}")

            if st.button("Registrar pedido y Emitir Comprobante"):
                if tipo_doc != "PRECUENTA" and total_pagado + 0.01 < total_neto:
                    st.error("El monto pagado es menor al total a pagar.")
                else:
                    id_mesa = int(mesas_df[mesas_df["etiqueta"] == mesa_sel]["id_mesa"].values[0])
                    id_emp = int(mozos_df[mozos_df["mozo"] == mozo_sel]["id_empleado"].values[0])
                    id_cli = int(clientes_df[clientes_df["cli"] == cli_sel]["id_cliente"].values[0])
                    id_usr = int(turno_df["id_usuario"].values[0])
                    serie = tipo_doc[0] + "001"
                    num_doc = datetime.now().strftime("%H%M%S")

                    cur = conn.cursor()
                    cur.execute(
                        "INSERT INTO pedido (id_cliente, id_empleado, id_mesa, estado) VALUES (?, ?, ?, ?)",
                        (id_cli, id_emp, id_mesa, "ABIERTO" if tipo_doc == "PRECUENTA" else "CERRADO")
                    )
                    id_ped = cur.lastrowid

                    for it in st.session_state.comanda:
                        cur.execute(
                            "INSERT INTO detalle_pedido (id_pedido, id_producto, cantidad, precio_unitario, estado) VALUES (?, ?, ?, ?, ?)",
                            (id_ped, it["id_producto"], it["cantidad"], it["precio_unitario"], "ENTREGADO")
                        )

                    cur.execute("""
                        INSERT INTO venta (id_pedido, id_cliente, id_usuario, tipo_documento, serie, numero_documento, moneda, subtotal, descuento_total, igv_total, total, estado)
                        VALUES (?, ?, ?, ?, ?, ?, 'PEN', ?, ?, ?, ?, ?)
                    """, (id_ped, id_cli, id_usr, tipo_doc, serie, num_doc, sub_sin_igv, dcto, igv_calc, total_neto, "PENDIENTE" if tipo_doc == "PRECUENTA" else "PAGADA"))
                    id_vta = cur.lastrowid

                    if dcto > 0:
                        cur.execute("INSERT INTO descuento (id_venta, id_usuario, tipo, valor, motivo) VALUES (?, ?, 'MONTO', ?, 'Descuento aplicado en caja')", (id_vta, id_usr, dcto))

                    for it in st.session_state.comanda:
                        cur.execute("""
                            INSERT INTO detalle_venta (id_venta, id_producto, cantidad, precio_unitario, porcentaje_igv, subtotal)
                            VALUES (?, ?, ?, ?, 18, ?)
                        """, (id_vta, it["id_producto"], it["cantidad"], it["precio_unitario"], it["subtotal"]))

                        if tipo_doc != "PRECUENTA":
                            almacen_dest = 1 if it["categoria"] == "Bebidas" else 2
                            cur.execute("""
                                INSERT INTO movimiento_inventario (id_producto, id_almacen, id_usuario, tipo, cantidad, costo_unitario, documento_referencia, observacion)
                                VALUES (?, ?, ?, 'SALIDA_VENTA', ?, 0, ?, 'Descarga automática por venta')
                            """, (it["id_producto"], almacen_dest, id_usr, it["cantidad"], f"{serie}-{num_doc}"))

                    if tipo_doc != "PRECUENTA":
                        if pago_ef > 0:
                            cur.execute("INSERT INTO pago (id_venta, metodo_pago, moneda, monto, tipo_cambio) VALUES (?, 'EFECTIVO', 'PEN', ?, 1.0)", (id_vta, pago_ef - vuelto))
                        if pago_tc > 0:
                            cur.execute("INSERT INTO pago (id_venta, metodo_pago, moneda, monto, tipo_cambio) VALUES (?, 'TARJETA_CREDITO', 'PEN', ?, 1.0)", (id_vta, pago_tc))
                        if pago_usd > 0:
                            cur.execute("INSERT INTO pago (id_venta, metodo_pago, moneda, monto, tipo_cambio) VALUES (?, 'EFECTIVO', 'USD', ?, ?)", (id_vta, pago_usd, tc_usd))
                        cur.execute("UPDATE mesa SET estado = 'LIBRE' WHERE id_mesa = ?", (id_mesa,))
                    else:
                        cur.execute("UPDATE mesa SET estado = 'OCUPADA' WHERE id_mesa = ?", (id_mesa,))

                    conn.commit()
                    st.session_state.comanda = []
                    st.session_state["ultimo_id_venta"] = id_vta
                    st.success(f"Comprobante {tipo_doc} {serie}-{num_doc} registrado correctamente.")

        if "ultimo_id_venta" in st.session_state:
            st.markdown("#### Vista Previa del Comprobante Emitido")
            mostrar_comprobante_ticket(conn, st.session_state["ultimo_id_venta"])

# ---------------------------------------------------------
# MÓDULO 3: PRODUCTOS, RECETAS Y COSTOS
# ---------------------------------------------------------
elif menu == "3. Productos, Recetas y Costos":
    t1, t2 = st.tabs(["Catálogo de Productos", "Recetas e Insumos"])

    with t1:
        st.subheader("Catálogo de Entradas, Segundos, Bebidas e Insumos")
        df_p = pd.read_sql_query("""
            SELECT p.codigo, p.nombre, c.nombre AS categoria, u.abreviatura AS unidad,
                   p.tipo, p.precio_venta, p.costo_promedio, p.stock_minimo, p.stock_maximo, p.estado
            FROM producto p
            JOIN categoria c ON p.id_categoria = c.id_categoria
            JOIN unidad_medida u ON p.id_unidad = u.id_unidad
            ORDER BY c.id_categoria, p.nombre
        """, conn)
        if not df_p.empty:
            df_p["tipo"] = df_p["tipo"].apply(formatear_texto_codigo)
            df_p["estado"] = df_p["estado"].apply(formatear_texto_codigo)
            df_p.columns = [
                "Código", "Producto", "Categoría", "Unidad", "Tipo",
                "Precio de Venta (S/.)", "Costo Promedio (S/.)", "Stock Mínimo", "Stock Máximo", "Estado"
            ]
        st.dataframe(df_p, use_container_width=True, hide_index=True)

        with st.expander("Registrar Nuevo Producto"):
            c1, c2, c3 = st.columns(3)
            cod = c1.text_input("Código (ejemplo: SEG007)")
            nom = c2.text_input("Nombre del Producto")
            tipo = c3.selectbox("Tipo de Producto", ["PLATO", "BEBIDA", "INSUMO", "OTRO"])
            cats = pd.read_sql_query("SELECT id_categoria, nombre FROM categoria", conn)
            ums = pd.read_sql_query("SELECT id_unidad, nombre FROM unidad_medida", conn)
            c4, c5, c6 = st.columns(3)
            cat_s = c4.selectbox("Categoría", cats["nombre"])
            um_s = c5.selectbox("Unidad de Medida", ums["nombre"])
            pv = c6.number_input("Precio de Venta (S/.)", min_value=0.0, value=0.0)
            cp = st.number_input("Costo Promedio (S/.)", min_value=0.0, value=0.0)
            if st.button("Guardar Producto"):
                if cod and nom:
                    try:
                        id_c = int(cats[cats["nombre"] == cat_s]["id_categoria"].values[0])
                        id_u = int(ums[ums["nombre"] == um_s]["id_unidad"].values[0])
                        conn.execute("""
                            INSERT INTO producto (id_categoria, id_unidad, codigo, nombre, tipo, precio_venta, costo_promedio)
                            VALUES (?, ?, ?, ?, ?, ?, ?)
                        """, (id_c, id_u, cod.strip().upper(), nom.strip(), tipo, pv, cp))
                        conn.commit()
                        st.success("Producto registrado correctamente.")
                        st.rerun()
                    except sqlite3.IntegrityError:
                        st.error(f"El código '{cod}' ya existe en el catálogo. Ingrese un código diferente.")

    with t2:
        st.subheader("Detalle de Recetas e Insumos")
        recetas_df = pd.read_sql_query("""
            SELECT r.id_receta, p.codigo, p.nombre AS plato, r.nombre AS receta, r.rendimiento,
                   r.porcentaje_servicio, r.porcentaje_utilidad
            FROM receta r
            JOIN producto p ON r.id_producto = p.id_producto
        """, conn)

        if not recetas_df.empty:
            recetas_vista = recetas_df.copy()
            recetas_vista.columns = [
                "ID Receta", "Código", "Plato", "Nombre de Receta",
                "Rendimiento", "Porcentaje de Servicio (%)", "Porcentaje de Utilidad (%)"
            ]
            st.dataframe(recetas_vista, use_container_width=True, hide_index=True)

            rec_sel = st.selectbox("Ver insumos de la receta:", recetas_df["receta"])
            id_rec = int(recetas_df[recetas_df["receta"] == rec_sel]["id_receta"].values[0])
            det_r = pd.read_sql_query("""
                SELECT p.codigo, p.nombre AS insumo, u.abreviatura AS unidad,
                       dr.cantidad, dr.costo_referencial, ROUND(dr.cantidad * dr.costo_referencial, 2) AS costo_total
                FROM detalle_receta dr
                JOIN producto p ON dr.id_insumo = p.id_producto
                JOIN unidad_medida u ON p.id_unidad = u.id_unidad
                WHERE dr.id_receta = ?
            """, conn, params=(id_rec,))
            costo_total_insumos = det_r["costo_total"].sum()
            det_r.columns = [
                "Código", "Insumo", "Unidad de Medida", "Cantidad Requerida",
                "Costo Referencial (S/.)", "Costo Total (S/.)"
            ]
            st.dataframe(det_r, use_container_width=True, hide_index=True)
            st.metric("Costo Total de Insumos", f"S/. {costo_total_insumos:.2f}")

# ---------------------------------------------------------
# MÓDULO 4: COMPRAS, ALMACENES Y KARDEX
# ---------------------------------------------------------
elif menu == "4. Compras, Almacenes y Kardex":
    t1, t2, t3 = st.tabs(["Stock Actual", "Kardex", "Registrar Movimiento"])

    with t1:
        st.subheader("Stock Actual por Almacén")
        stock_df = pd.read_sql_query("SELECT * FROM vw_stock_actual WHERE stock_actual <> 0", conn)
        if not stock_df.empty:
            stock_df = stock_df[["codigo", "producto", "almacen", "stock_actual", "stock_minimo", "stock_maximo"]]
            stock_df.columns = [
                "Código", "Producto", "Almacén", "Stock Actual", "Stock Mínimo", "Stock Máximo"
            ]
        st.dataframe(stock_df, use_container_width=True, hide_index=True)

    with t2:
        st.subheader("Historial de Entradas y Salidas")
        kardex_df = pd.read_sql_query("SELECT * FROM vw_kardex ORDER BY id_movimiento DESC", conn)
        if not kardex_df.empty:
            kardex_df["tipo"] = kardex_df["tipo"].apply(formatear_texto_codigo)
            kardex_df.columns = [
                "ID Movimiento", "Fecha y Hora", "Código", "Producto", "Almacén",
                "Tipo de Movimiento", "Entrada", "Salida", "Costo Unitario (S/.)", "Documento de Referencia"
            ]
        st.dataframe(kardex_df, use_container_width=True, hide_index=True)

    with t3:
        st.subheader("Registrar Movimiento de Inventario")
        prods = pd.read_sql_query("SELECT id_producto, nombre FROM producto ORDER BY nombre", conn)
        alms = pd.read_sql_query("SELECT id_almacen, nombre FROM almacen", conn)
        opciones_mov = {
            "Ingreso por Compra": "INGRESO_COMPRA",
            "Ingreso por Ajuste": "INGRESO_AJUSTE",
            "Salida por Ajuste": "SALIDA_AJUSTE",
            "Salida por Transformación": "SALIDA_TRANSFORMACION"
        }
        tipo_m_label = st.selectbox("Tipo de Movimiento", list(opciones_mov.keys()))
        tipo_m = opciones_mov[tipo_m_label]
        p_s = st.selectbox("Producto", prods["nombre"])
        a_s = st.selectbox("Almacén", alms["nombre"])
        cant_m = st.number_input("Cantidad", min_value=0.01, value=5.0)
        costo_m = st.number_input("Costo Unitario (S/.)", min_value=0.0, value=10.0)
        doc_ref = st.text_input("Documento de Referencia", value="GUIA-001")
        obs_m = st.text_input("Observación", value="Movimiento registrado en almacén")
        if st.button("Grabar Movimiento"):
            id_p = int(prods[prods["nombre"] == p_s]["id_producto"].values[0])
            id_a = int(alms[alms["nombre"] == a_s]["id_almacen"].values[0])
            conn.execute("""
                INSERT INTO movimiento_inventario (id_producto, id_almacen, id_usuario, tipo, cantidad, costo_unitario, documento_referencia, observacion)
                VALUES (?, ?, 1, ?, ?, ?, ?, ?)
            """, (id_p, id_a, tipo_m, cant_m, costo_m, doc_ref, obs_m))
            conn.commit()
            st.success("Movimiento registrado correctamente en el Kardex.")

# ---------------------------------------------------------
# MÓDULO 5: CAJA, TURNOS (X / Z) Y REPORTES
# ---------------------------------------------------------
elif menu == "5. Caja, Turnos (X / Z) y Reportes":
    st.subheader("Cierres de Caja (X / Z) y Reportes de Ventas")

    c1, c2 = st.columns(2)
    with c1:
        st.markdown("#### Resumen por Tipo de Documento")
        res_doc = pd.read_sql_query("""
            SELECT tipo_documento, COUNT(*) AS cantidad, ROUND(SUM(subtotal), 2) AS subtotal,
                   ROUND(SUM(igv_total), 2) AS igv, ROUND(SUM(total), 2) AS total
            FROM venta
            WHERE estado = 'PAGADA'
            GROUP BY tipo_documento
        """, conn)
        if not res_doc.empty:
            res_doc.columns = ["Tipo de Documento", "Cantidad", "Subtotal (S/.)", "IGV (S/.)", "Total (S/.)"]
        st.dataframe(res_doc, use_container_width=True, hide_index=True)

    with c2:
        st.markdown("#### Arqueo por Método de Pago")
        res_pago = pd.read_sql_query("""
            SELECT metodo_pago, moneda, ROUND(SUM(monto), 2) AS total_recaudado
            FROM pago
            GROUP BY metodo_pago, moneda
        """, conn)
        if not res_pago.empty:
            res_pago["metodo_pago"] = res_pago["metodo_pago"].apply(formatear_texto_codigo)
            res_pago.columns = ["Método de Pago", "Moneda", "Total Recaudado"]
        st.dataframe(res_pago, use_container_width=True, hide_index=True)

    st.markdown("#### Ejecutar Cierre de Caja (X o Z)")
    cc1, cc2 = st.columns(2)
    tipo_cierre = cc1.selectbox("Tipo de Cierre", ["X", "Z"])
    obs_cierre = cc2.text_input("Observación de cierre", value="Cierre conforme")
    if st.button(f"Registrar Cierre {tipo_cierre}"):
        turno_act = pd.read_sql_query("SELECT id_turno, id_usuario FROM turno_caja WHERE estado = 'ABIERTO' ORDER BY id_turno DESC LIMIT 1", conn)
        if turno_act.empty:
            st.warning("No hay un turno de caja abierto actualmente.")
        else:
            id_t = int(turno_act["id_turno"].values[0])
            id_u = int(turno_act["id_usuario"].values[0])
            tot_pen = pd.read_sql_query("SELECT COALESCE(SUM(total),0) AS t FROM venta WHERE estado='PAGADA' AND moneda='PEN'", conn)["t"].values[0]
            tot_ef = pd.read_sql_query("SELECT COALESCE(SUM(monto),0) AS t FROM pago WHERE metodo_pago='EFECTIVO'", conn)["t"].values[0]
            tot_tj = pd.read_sql_query("SELECT COALESCE(SUM(monto),0) AS t FROM pago WHERE metodo_pago LIKE 'TARJETA%'", conn)["t"].values[0]
            conn.execute("""
                INSERT INTO cierre_caja (id_turno, id_usuario, tipo_cierre, total_ventas_pen, total_efectivo, total_tarjetas, observacion)
                VALUES (?, ?, ?, ?, ?, ?, ?)
            """, (id_t, id_u, tipo_cierre, float(tot_pen), float(tot_ef), float(tot_tj), obs_cierre))
            if tipo_cierre == "Z":
                conn.execute("UPDATE turno_caja SET estado = 'CERRADO', fecha_cierre = datetime('now','localtime') WHERE id_turno = ?", (id_t,))
            conn.commit()
            st.success(f"Cierre {tipo_cierre} registrado exitosamente.")

    st.markdown("#### Registro Detallado de Ventas")
    ventas_df = pd.read_sql_query("""
        SELECT v.id_venta, v.fecha_venta, v.tipo_documento, v.serie || '-' || v.numero_documento AS comprobante,
               c.numero_documento AS ruc_dni, c.nombres || ' ' || COALESCE(c.apellidos,'') AS cliente,
               v.subtotal, v.igv_total, v.total, v.estado
        FROM venta v
        LEFT JOIN cliente c ON v.id_cliente = c.id_cliente
        ORDER BY v.id_venta DESC
    """, conn)
    if not ventas_df.empty:
        ventas_vista = ventas_df.drop(columns=["id_venta"]).copy()
        ventas_vista["estado"] = ventas_vista["estado"].apply(formatear_texto_codigo)
        ventas_vista.columns = [
            "Fecha y Hora", "Tipo de Documento", "Comprobante", "RUC / DNI",
            "Cliente", "Subtotal (S/.)", "IGV (S/.)", "Total (S/.)", "Estado"
        ]
        st.dataframe(ventas_vista, use_container_width=True, hide_index=True)

        st.markdown("#### Visualizar Comprobante Impreso (Boleta / Factura / Pre-cuenta)")
        opciones_vta = {
            f"{r['tipo_documento']} {r['comprobante']} - {r['cliente']} (S/. {r['total']:.2f})": int(r["id_venta"])
            for _, r in ventas_df.iterrows()
        }
        vta_sel = st.selectbox("Seleccione un comprobante para ver su formato impreso:", list(opciones_vta.keys()))
        mostrar_comprobante_ticket(conn, opciones_vta[vta_sel])
    else:
        st.info("Aún no hay ventas registradas.")
