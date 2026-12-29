import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/prestamo_ubicacion.dart';
import '../../providers/prestamos_provider.dart';
import '../../services/print_service.dart';
import '../../utils/mapa_externo.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../clients/widgets/cliente_foto.dart';
import '../pedidos/widgets/entrega_piezas.dart';
import '../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../pedidos/widgets/pedido_piezas.dart';
import '../pedidos/widgets/resumen_piezas.dart';
import '../products/widgets/rangos_precio.dart';
import 'registrar_devolucion_screen.dart';
import 'widgets/prestamo_piezas.dart';
import 'widgets/prestamo_vista.dart';

/// Un préstamo: qué falta devolver, a quién se prestó y sus devoluciones.
class PrestamoDetalleScreen extends StatefulWidget {
  final dynamic prestamo;

  /// 'cliente', 'evento' o 'proveedor'.
  final String tipo;

  const PrestamoDetalleScreen({
    super.key,
    required this.prestamo,
    required this.tipo,
  });

  @override
  State<PrestamoDetalleScreen> createState() => _PrestamoDetalleScreenState();
}

class _PrestamoDetalleScreenState extends State<PrestamoDetalleScreen> {
  late final _prestamo = PrestamoVista(widget.prestamo, widget.tipo);
  bool _imprimiendo = false;
  bool _anulando = false;

  /// Pide el motivo (mínimo 10 letras). null si se canceló.
  Future<String?> _pedirMotivo(String titulo, String texto) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) {
          final motivo = controller.text.trim();
          final valido = motivo.length >= 10;
          return AlertDialog(
            title: Text(titulo),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(texto),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  autofocus: true,
                  maxLines: 3,
                  maxLength: 500,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => setDialog(() {}),
                  decoration: InputDecoration(
                    labelText: 'Motivo',
                    helperText: valido ? null : 'Al menos 10 letras',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB91C1C),
                ),
                onPressed: valido ? () => Navigator.pop(context, motivo) : null,
                child: const Text('Anular'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _anularPrestamo() async {
    final motivo = await _pedirMotivo(
      'Anular préstamo #${_prestamo.id}',
      'Lo que falta devolver deja de contarse como deuda y el stock de '
          'envases vuelve a como estaba. No se puede deshacer.',
    );
    if (motivo == null || !mounted) return;

    setState(() => _anulando = true);
    final prestamos = context.read<PrestamosProvider>();
    final id = _prestamo.id;
    final ok = await switch (widget.tipo) {
      'evento' => prestamos.anularPrestamoEvento(id, razonAnulacion: motivo),
      'proveedor' => prestamos.anularPrestamoProveedor(
        id,
        razonAnulacion: motivo,
      ),
      _ => prestamos.anularPrestamoCliente(id, razonAnulacion: motivo),
    };
    if (!mounted) return;
    setState(() => _anulando = false);
    avisarPrestamo(
      context,
      ok
          ? 'Préstamo anulado'
          : prestamos.error ?? 'No se pudo anular el préstamo',
      error: !ok,
    );
    // Lo de esta pantalla ya no está al día: la lista se vuelve a cargar
    if (ok) Navigator.pop(context, true);
  }

  Future<void> _anularDevolucion(
    int numero,
    PrestamoDevolucion devolucion,
  ) async {
    final motivo = await _pedirMotivo(
      'Anular devolución $numero',
      'Lo devuelto vuelve a quedar pendiente y se revierte el stock de '
          'envases. No se puede deshacer.',
    );
    if (motivo == null || !mounted) return;

    setState(() => _anulando = true);
    final prestamos = context.read<PrestamosProvider>();
    final ok = await prestamos.anularDevolucion(
      widget.tipo,
      _prestamo.id,
      devolucion.id,
      razonAnulacion: motivo,
    );
    if (!mounted) return;
    setState(() => _anulando = false);
    avisarPrestamo(
      context,
      ok
          ? 'Devolución anulada'
          : prestamos.error ?? 'No se pudo anular la devolución',
      error: !ok,
    );
    if (ok) Navigator.pop(context, true);
  }

  Future<void> _devolver() async {
    final registrada = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => RegistrarDevolucionScreen(
          prestamo: widget.prestamo,
          tipo: widget.tipo,
        ),
      ),
    );
    // Lo de esta pantalla ya no está al día: la lista se vuelve a cargar
    if (registrada == true && mounted) Navigator.pop(context);
  }

  Future<void> _imprimir() async {
    setState(() => _imprimiendo = true);
    var listo = false;
    try {
      listo = await PrintService().downloadDocument(
        documentoId: _prestamo.id,
        documentType: switch (widget.tipo) {
          'evento' => PrintDocumentType.prestamoEvento,
          'proveedor' => PrintDocumentType.prestamoProveedor,
          _ => PrintDocumentType.prestamoCliente,
        },
        format: PrintFormat.ticket80,
      );
    } catch (e) {
      debugPrint('❌ Error imprimiendo préstamo: $e');
    }
    if (!mounted) return;
    setState(() => _imprimiendo = false);
    avisarPrestamo(
      context,
      listo ? 'Comprobante descargado' : 'No se pudo descargar el comprobante',
      error: !listo,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _prestamo;

    return Scaffold(
      appBar: CustomGradientAppBar(
        title: 'Préstamo #${p.id}',
        actions: [
          IconButton(
            onPressed: _imprimiendo ? null : _imprimir,
            tooltip: 'Imprimir',
            icon: _imprimiendo
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.print_outlined),
          ),
          if (!p.cancelado)
            PopupMenuButton<String>(
              enabled: !_anulando,
              tooltip: 'Más opciones',
              onSelected: (_) => _anularPrestamo(),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'anular',
                  child: ListTile(
                    leading: Icon(Icons.block, color: Color(0xFFB91C1C)),
                    title: Text('Anular préstamo'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + (p.activo ? 0 : MediaQuery.paddingOf(context).bottom),
        ),
        children: [
          _buildCabecera(),
          if (p.vencido) ...[
            const SizedBox(height: 12),
            PedidoAviso(
              icono: Icons.warning_amber_rounded,
              color: PedidoAviso.rojo(context),
              titulo: 'Devolución atrasada',
              texto: 'Debía volver el ${fechaCorta(p.devolverEl)}',
            ),
          ],
          if (p.articulos.isNotEmpty) ...[
            const ResumenTitulo('Artículos prestados'),
            for (final (i, articulo) in p.articulos.indexed)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                child: _Articulo(articulo, activo: p.activo),
              ),
          ],
          const ResumenTitulo('Datos'),
          PedidoDatos([
            for (final (nombre, valor) in [
              if (p.referencia.isNotEmpty) ('Referencia', p.referencia),
              ...p.datos,
              ('Prestado el', fechaCorta(p.prestadoEl)),
              if (p.devolverEl != null)
                ('Devolver hasta', fechaCorta(p.devolverEl)),
              ('Garantía', 'Bs ${p.garantia.toStringAsFixed(2)}'),
              if ((p.almacen ?? '').isNotEmpty) ('Almacén', p.almacen!),
              if ((p.chofer ?? '').isNotEmpty) ('Chofer', p.chofer!),
              if ((p.vehiculo ?? '').isNotEmpty) ('Vehículo', p.vehiculo!),
            ])
              (nombre, PedidoDatos.texto(valor)),
          ]),
          if (p.observaciones.isNotEmpty) ...[
            const ResumenTitulo('Observaciones'),
            PedidoTexto(p.observaciones),
          ],
          if (p.ubicaciones.isNotEmpty) ...[
            ResumenTitulo(
              p.ubicaciones.length == 1 ? 'Ubicación' : 'Ubicaciones',
            ),
            for (final (i, ubicacion) in p.ubicaciones.indexed)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                child: _Ubicacion(ubicacion),
              ),
          ],
          if (p.devoluciones.isNotEmpty) ...[
            const ResumenTitulo('Devoluciones'),
            for (final (i, devolucion) in p.devoluciones.indexed)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                child: _Devolucion(
                  i + 1,
                  devolucion,
                  articulos: p.articulos,
                  onAnular: !p.cancelado && !devolucion.anulada && !_anulando
                      ? () => _anularDevolucion(i + 1, devolucion)
                      : null,
                ),
              ),
          ],
        ],
      ),
      bottomNavigationBar: p.activo
          ? BarraAccion(texto: 'Registrar devolución', onTap: _devolver)
          : null,
    );
  }

  Widget _buildCabecera() {
    final p = _prestamo;
    final (estado, color) = p.etiqueta;
    final foto = p.foto ?? '';
    final imagen = PrestamoFoto.de(p, lado: 64);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (foto.isEmpty)
                imagen
              else
                Semantics(
                  button: true,
                  label: 'Ver foto',
                  child: GestureDetector(
                    onTap: () => verFotoCompleta(context, foto),
                    child: imagen,
                  ),
                ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.titulo,
                      style: TextStyle(
                        fontSize: 13,
                        color: HomeEstilo.textoSuave(context),
                      ),
                    ),
                    Text(
                      p.nombre,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    EstadoEtiqueta(estado, color),
                  ],
                ),
              ),
            ],
          ),
          if (p.telefonos.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final telefono in p.telefonos) PrestamoTelefono(telefono),
          ],
        ],
      ),
    );
  }
}

/// Cuánto se prestó de un artículo, cuánto volvió y cuánto falta.
class _Articulo extends StatelessWidget {
  final PrestamoArticulo articulo;

  /// Si no, ya no se espera que vuelva nada.
  final bool activo;

  const _Articulo(this.articulo, {required this.activo});

  @override
  Widget build(BuildContext context) {
    final a = articulo;
    final volvieron = a.prestadas - a.faltan;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.nombre,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      a.tipo,
                      style: TextStyle(
                        fontSize: 13,
                        color: HomeEstilo.textoSuave(context),
                      ),
                    ),
                  ],
                ),
              ),
              if (activo) ...[
                const SizedBox(width: 12),
                Text(
                  a.faltan == 0 ? 'Todo devuelto' : 'Faltan ${a.faltan}',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: a.faltan == 0
                        ? RangoEnCarrito.verde(context)
                        : HomeEstilo.acento(context),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: a.prestadas == 0 ? 0 : volvieron / a.prestadas,
              minHeight: 8,
              backgroundColor: HomeEstilo.fondoSuave(context),
              color: const Color(0xFF16A34A),
              semanticsLabel: 'Devuelto',
            ),
          ),
          const SizedBox(height: 12),
          PrestamoCuenta([
            ('Prestado', a.prestadas, null),
            ('En buen estado', a.buenas, RangoEnCarrito.verde(context)),
            (
              'Dañado',
              a.danadas,
              a.danadas > 0 ? PrestamoCuenta.naranja(context) : null,
            ),
          ]),
        ],
      ),
    );
  }
}

class _Ubicacion extends StatelessWidget {
  final PrestamoUbicacion ubicacion;

  const _Ubicacion(this.ubicacion);

  @override
  Widget build(BuildContext context) {
    final u = ubicacion;
    final latitud =
        double.tryParse(u.latitud ?? '') ?? u.direccionCliente?.latitud ?? 0;
    final longitud =
        double.tryParse(u.longitud ?? '') ?? u.direccionCliente?.longitud ?? 0;
    final localidad = u.localidad?.nombre ?? '';
    // Cada dato una vez: a veces las observaciones repiten la dirección
    final lineas = <String>{
      for (final t in [
        u.direccion,
        u.direccionCliente?.direccion,
        u.direccionCliente?.observaciones,
        localidad,
      ])
        if ((t ?? '').trim().isNotEmpty) t!.trim(),
    }.toList();
    if (lineas.isEmpty) lineas.add('Punto en el mapa');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.location_on_outlined,
                color: HomeEstilo.acento(context),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, linea) in lineas.indexed)
                      Text(
                        linea,
                        style: i == 0
                            ? const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              )
                            : TextStyle(
                                fontSize: 14,
                                color: HomeEstilo.textoSuave(context),
                              ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          // 0, 0 es que no hay punto
          if (latitud != 0 || longitud != 0) ...[
            const SizedBox(height: 12),
            BotonSuave(
              Icons.map_outlined,
              'Ver en el mapa',
              onTap: () => abrirEnMapa(context, latitud, longitud),
            ),
          ],
        ],
      ),
    );
  }
}

class _Devolucion extends StatelessWidget {
  final int numero;
  final PrestamoDevolucion devolucion;
  final List<PrestamoArticulo> articulos;

  /// null: no se puede anular (ya anulada o préstamo anulado).
  final VoidCallback? onAnular;

  const _Devolucion(
    this.numero,
    this.devolucion, {
    required this.articulos,
    this.onAnular,
  });

  @override
  Widget build(BuildContext context) {
    final d = devolucion;
    final suave = TextStyle(
      fontSize: 13,
      height: 1.4,
      color: HomeEstilo.textoSuave(context),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Devolución $numero',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (d.anulada) ...[
                const EstadoEtiqueta('Anulada', '#DC2626'),
                const SizedBox(width: 8),
              ],
              Text(fechaCorta(fechaPrestamo(d.fecha)), style: suave),
            ],
          ),
          if (d.anulada) Text('No cuenta en lo devuelto', style: suave),
          for (final articulo in articulos)
            if (d.cantidades[articulo.id] case (
              final buenas,
              final danadas,
            ) when buenas + danadas > 0) ...[
              const SizedBox(height: 12),
              Text(
                articulo.nombre,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              PrestamoCuenta([
                ('En buen estado', buenas, RangoEnCarrito.verde(context)),
                (
                  'Dañado',
                  danadas,
                  danadas > 0 ? PrestamoCuenta.naranja(context) : null,
                ),
              ]),
            ],
          const SizedBox(height: 12),
          Text(
            [
              'Garantía devuelta: Bs ${d.garantia.toStringAsFixed(2)}',
              if (d.cobrado > 0)
                'Cobrado por daños: Bs ${d.cobrado.toStringAsFixed(2)}',
              if (d.observaciones.isNotEmpty) d.observaciones,
            ].join('\n'),
            style: suave,
          ),
          if (onAnular != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onAnular,
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFB91C1C),
                ),
                icon: const Icon(Icons.block, size: 18),
                label: const Text('Anular devolución'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
