import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../models/models.dart';
import '../../../providers/providers.dart';
import '../../../services/image_compression_service.dart';
import '../../../widgets/splash_carga.dart';
import '../../../widgets/widgets.dart';
import '../../pedidos/widgets/entrega_piezas.dart';
import '../../pedidos/widgets/pedido_piezas.dart';
import '../../pedidos/widgets/resumen_piezas.dart';
import '../../reportes/widgets/reporte_ventas_piezas.dart' show montoTexto;
import '../widgets/prestamo_piezas.dart';
import 'widgets/visita_piezas.dart';

/// Registra cómo fue la entrega de una venta o, con [visita], corrige una ya
/// registrada. Devuelve true si se guardó.
class ConfirmarEntregaVentaScreen extends StatefulWidget {
  final int entregaId;
  final Venta venta;
  final EntregaVentaConfirmacion? visita;

  const ConfirmarEntregaVentaScreen({
    super.key,
    required this.entregaId,
    required this.venta,
    this.visita,
  });

  @override
  State<ConfirmarEntregaVentaScreen> createState() =>
      _ConfirmarEntregaVentaScreenState();
}

/// Cómo terminó la visita.
enum _Resultado {
  completa(
    'COMPLETA',
    'Entrega completa',
    Icons.check_circle_outline,
    Color(0xFF15803D),
  ),
  parcial(
    'DEVOLUCION_PARCIAL',
    'Devolución parcial',
    Icons.undo,
    Color(0xFFB45309),
  ),
  cerrado(
    'CLIENTE_CERRADO',
    'Cliente cerrado',
    Icons.lock_outline,
    Color(0xFF2563EB),
  ),
  rechazo(
    'RECHAZADO',
    'Rechazo total',
    Icons.cancel_outlined,
    Color(0xFFDC2626),
  );

  final String codigo;
  final String nombre;
  final IconData icono;
  final Color color;

  const _Resultado(this.codigo, this.nombre, this.icono, this.color);
}

class _ConfirmarEntregaVentaScreenState
    extends State<ConfirmarEntregaVentaScreen> {
  final _efectivo = TextEditingController();
  final _qr = TextEditingController();
  final _observaciones = TextEditingController();

  _Resultado? _resultado = _Resultado.completa;

  /// Unidades devueltas por id de detalle.
  final _devueltas = <int, int>{};

  /// Enlaces de las ya guardadas y [File] de las nuevas.
  final _fotos = <Object>[];

  /// Los ids de los dos medios de pago; null hasta que el servidor los dé.
  ({int efectivo, int qr})? _medios;
  bool _falloMedios = false;
  bool _guardando = false;

  List<VentaDetalle> get _detalles => widget.venta.detalles;

  List<DesglosePago> get _pagosGuardados =>
      widget.visita?.desglosePageos ?? const [];

  /// Cobros guardados con otro medio (tarjeta): no se editan, pero cuentan.
  Iterable<DesglosePago> get _otrosPagos => _pagosGuardados.where(
    (pago) =>
        pago.tipoPagoId != _medios?.efectivo && pago.tipoPagoId != _medios?.qr,
  );

  /// A crédito no se cobra al entregar, salvo que ya se haya cobrado algo.
  bool get _credito =>
      widget.venta.tipoPago?.codigo == 'CREDITO' &&
      (widget.visita?.totalDineroRecibido ?? 0) == 0;

  bool get _recibioProductos =>
      _resultado == _Resultado.completa || _resultado == _Resultado.parcial;

  bool get _cobra => _recibioProductos && !_credito;

  double get _montoDevuelto => _resultado != _Resultado.parcial
      ? 0
      : _detalles.fold(
          0,
          (suma, d) => suma + (_devueltas[d.id] ?? 0) * d.precioUnitario,
        );

  double get _aCobrar =>
      (widget.venta.total - _montoDevuelto).clamp(0, double.infinity);

  double get _otros => _otrosPagos.fold(0, (suma, pago) => suma + pago.monto);

  double get _cobrado =>
      MontoCampo.valor(_efectivo) + MontoCampo.valor(_qr) + _otros;

  /// Positivo: falta cobrar. Negativo: se cobró de más.
  double get _falta => _aCobrar - _cobrado;

  @override
  void initState() {
    super.initState();
    if (widget.visita case final visita?) _leer(visita);
    _cargarMedios();
  }

  @override
  void dispose() {
    _efectivo.dispose();
    _qr.dispose();
    _observaciones.dispose();
    super.dispose();
  }

  void _leer(EntregaVentaConfirmacion visita) {
    // Las antiguas guardaban el motivo en tipoNovedad
    final tipo = visita.tipoConfirmacion == 'CON_NOVEDAD'
        ? visita.tipoNovedad
        : visita.tipoConfirmacion;
    _resultado = _Resultado.values
        .where((resultado) => resultado.codigo == tipo)
        .firstOrNull;

    for (final devuelto
        in (visita.productosDevueltos ?? const []).whereType<Map>()) {
      final cantidad = num.tryParse('${devuelto['cantidad']}')?.round() ?? 0;
      for (final detalle in _detalles) {
        if ('${detalle.productoId}' == '${devuelto['producto_id']}') {
          _devueltas[detalle.id] = cantidad;
        }
      }
    }
    _fotos.addAll(visita.fotos ?? const []);
    _observaciones.text = _sinResultado(visita.observacionesLogistica ?? '');
  }

  /// Antes se guardaba el resultado delante de lo que escribió el chofer, y
  /// otra vez en cada corrección.
  static String _sinResultado(String texto) => texto
      .replaceFirst(
        RegExp(
          r'^(?:(?:↩️ |❌ |🔒 )?(?:Devolución parcial|Rechazo total|'
          r'Cliente cerrado(?:/No Disponible)?|Entrega completa)(?:\s*-\s*|$))+',
          caseSensitive: false,
          unicode: true,
        ),
        '',
      )
      .trim();

  Future<void> _cargarMedios() async {
    final respuesta = await context.read<EntregaProvider>().obtenerTiposPago();
    if (!mounted) return;
    int? idDe(String codigo) => (respuesta.data ?? const [])
        .whereType<Map>()
        .where((tipo) => '${tipo['codigo']}'.toUpperCase() == codigo)
        .firstOrNull?['id'];
    final efectivo = idDe('EFECTIVO');
    final qr = idDe('TRANSFERENCIA/QR');

    setState(() {
      _falloMedios = efectivo == null || qr == null;
      if (efectivo == null || qr == null) return;
      _medios = (efectivo: efectivo, qr: qr);
      // Recién con los ids se sabe a qué campo va cada cobro
      double guardado(int id) => _pagosGuardados
          .where((pago) => pago.tipoPagoId == id)
          .fold(0, (suma, pago) => suma + pago.monto);
      MontoCampo.escribir(_efectivo, guardado(efectivo));
      MontoCampo.escribir(_qr, guardado(qr));
    });
  }

  void _reintentarMedios() {
    setState(() => _falloMedios = false);
    _cargarMedios();
  }

  Future<void> _tomarFoto() async {
    try {
      final imagen = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 70,
      );
      if (imagen == null) return;
      final foto = await ImageCompressionService.comprimirYValidarImagen(
        File(imagen.path),
      );
      if (mounted) setState(() => _fotos.add(foto));
    } catch (e) {
      debugPrint('Error al tomar la foto: $e');
      if (mounted) {
        avisarPrestamo(context, 'No se pudo tomar la foto', error: true);
      }
    }
  }

  /// Qué falta para poder guardar; null si está todo.
  String? get _pendiente {
    final resultado = _resultado;
    if (resultado == null) return 'Elige cómo fue la entrega';
    if (resultado == _Resultado.parcial) {
      if (_devueltas.values.every((cantidad) => cantidad == 0)) {
        return 'Indica qué productos devolvió';
      }
      if (_detalles.every((d) => (_devueltas[d.id] ?? 0) >= d.cantidad)) {
        return 'Si devolvió todo, elige "Rechazo total"';
      }
    }
    if (resultado == _Resultado.cerrado && _fotos.isEmpty) {
      return 'Toma al menos una foto del lugar cerrado';
    }
    if (_cobra) {
      if (_medios == null) return 'Faltan cargar los medios de pago';
      if (resultado == _Resultado.completa && _cobrado == 0) {
        return 'Escribe cuánto cobraste en efectivo o QR';
      }
    }
    return null;
  }

  Future<bool> _confirmarDiferencia() async {
    final falta = _falta;
    final respuesta = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: Text(
          falta > 0
              ? 'Falta cobrar ${montoTexto(falta)}'
              : 'Cobraste ${montoTexto(-falta)} de más',
        ),
        content: Text(
          'Debía pagar ${montoTexto(_aCobrar)} y anotaste '
          '${montoTexto(_cobrado)}. ¿Está bien así?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo, false),
            child: const Text('Corregir'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogo, true),
            child: const Text('Sí, guardar'),
          ),
        ],
      ),
    );
    return respuesta ?? false;
  }

  Future<Map<String, dynamic>> _datos(_Resultado resultado) async {
    final texto = _observaciones.text.trim();
    final medios = _medios;
    final fotos = [
      for (final foto in _fotos)
        foto is File ? base64Encode(await foto.readAsBytes()) : '$foto',
    ];

    return {
      'tipo_confirmacion': resultado.codigo,
      'observaciones_logistica': texto.isEmpty ? resultado.nombre : texto,
      if (_recibioProductos && _credito) 'es_credito': true,
      if (_cobra && medios != null)
        'pagos': [
          for (final (id, monto) in [
            (medios.efectivo, MontoCampo.valor(_efectivo)),
            (medios.qr, MontoCampo.valor(_qr)),
          ])
            if (monto > 0) {'tipo_pago_id': id, 'monto': monto},
          for (final pago in _otrosPagos)
            {
              'tipo_pago_id': pago.tipoPagoId,
              'monto': pago.monto,
              'referencia': pago.referencia,
            },
        ],
      if (resultado == _Resultado.parcial)
        'productos_rechazados': [
          for (final MapEntry(:key, :value) in _devueltas.entries)
            if (value > 0) {'detalleVentaId': key, 'cantidadRechazada': value},
        ],
      // En una entrega completa no se ven, pero tampoco se borran
      if (resultado != _Resultado.completa) 'fotos': fotos,
    };
  }

  String get _mensajeGuardando {
    final conFotos =
        _resultado != _Resultado.completa && _fotos.any((foto) => foto is File);
    return switch ((widget.visita == null, conFotos)) {
      (true, false) => 'Registrando la entrega…',
      (true, true) => 'Enviando las fotos y registrando la entrega…',
      (false, false) => 'Guardando los cambios…',
      (false, true) => 'Enviando las fotos y guardando los cambios…',
    };
  }

  Future<void> _guardar() async {
    FocusScope.of(context).unfocus();
    final resultado = _resultado;
    final pendiente = _pendiente;
    if (resultado == null || pendiente != null) {
      avisarPrestamo(context, '$pendiente', error: true);
      return;
    }
    if (_cobra && _falta.abs() > 0.005 && !await _confirmarDiferencia()) return;
    if (!mounted) return;

    final entregas = context.read<EntregaProvider>();
    setState(() => _guardando = true);
    String? error;
    try {
      final datos = await _datos(resultado);
      // Un mínimo a la vista: si responde al instante solo se vería un parpadeo
      final (respuesta, _) = await (
        entregas.guardarVisita(
          entregaId: widget.entregaId,
          ventaId: widget.venta.id,
          visitaId: widget.visita?.id,
          datos: datos,
        ),
        Future<void>.delayed(const Duration(milliseconds: 800)),
      ).wait;
      if (!respuesta.success) error = respuesta.message;
    } catch (e) {
      debugPrint('Error al guardar la visita: $e');
      error = 'No se pudo guardar. Intenta de nuevo';
    }
    if (!mounted) return;

    if (error == null) {
      avisarPrestamo(
        context,
        widget.visita == null ? 'Entrega registrada' : 'Cambios guardados',
      );
      Navigator.pop(context, true);
      return;
    }
    setState(() => _guardando = false);
    avisarPrestamo(context, error, error: true);
  }

  @override
  Widget build(BuildContext context) => SplashEncima(
    mensaje: _guardando ? _mensajeGuardando : null,
    child: Scaffold(
      appBar: CustomGradientAppBar(
        title: widget.visita == null ? 'Registrar entrega' : 'Editar entrega',
      ),
      body: AbsorbPointer(
        absorbing: _guardando,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VisitaVenta(widget.venta),
              const ResumenTitulo('¿Cómo fue la entrega?'),
              for (final fila in const [
                [_Resultado.completa, _Resultado.parcial],
                [_Resultado.cerrado, _Resultado.rechazo],
              ]) ...[
                Row(
                  children: [
                    for (final (i, resultado) in fila.indexed) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(
                        child: ResumenOpcion(
                          icono: resultado.icono,
                          color: resultado.color,
                          titulo: resultado.nombre,
                          elegido: _resultado == resultado,
                          onTap: () => setState(() => _resultado = resultado),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
              ],
              if (_resultado == _Resultado.parcial) ...[
                const ResumenTitulo('¿Qué devolvió?', arriba: 14),
                VisitaDevoluciones(
                  detalles: _detalles,
                  devueltas: _devueltas,
                  onCambio: (id, cantidad) =>
                      setState(() => _devueltas[id] = cantidad),
                ),
              ],
              if (_recibioProductos) ..._buildCobro(),
              if (_resultado != null && _resultado != _Resultado.completa) ...[
                ResumenTitulo(
                  _resultado == _Resultado.cerrado
                      ? 'Fotos'
                      : 'Fotos (opcional)',
                ),
                VisitaFotos(
                  fotos: _fotos,
                  onTomar: _tomarFoto,
                  onQuitar: (i) => setState(() => _fotos.removeAt(i)),
                ),
              ],
              const SizedBox(height: 24),
              TextField(
                controller: _observaciones,
                minLines: 2,
                maxLines: 5,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Observaciones (opcional)',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: BarraAccion(
        texto: widget.visita == null ? 'Registrar entrega' : 'Guardar cambios',
        ocupado: _guardando,
        onTap: _guardar,
      ),
    ),
  );

  List<Widget> _buildCobro() {
    const titulo = ResumenTitulo('Cobro');
    if (_credito) {
      return [
        titulo,
        PedidoAviso(
          icono: Icons.credit_card,
          titulo: 'Venta a crédito',
          texto:
              'No se cobra ahora: quedan ${montoTexto(_aCobrar)} por cobrar.',
        ),
      ];
    }
    if (_falloMedios) {
      return [
        titulo,
        PedidoAviso(
          icono: Icons.cloud_off_outlined,
          texto: 'No se pudieron cargar los medios de pago.',
          color: PedidoAviso.rojo(context),
        ),
        const SizedBox(height: 10),
        BotonSuave(Icons.refresh, 'Reintentar', onTap: _reintentarMedios),
      ];
    }

    return [
      titulo,
      for (final (nombre, icono, campo) in [
        ('Efectivo', Icons.payments_outlined, _efectivo),
        ('QR / Transferencia', Icons.qr_code_2, _qr),
      ]) ...[
        MontoCampo(
          nombre: nombre,
          icono: icono,
          controller: campo,
          activo: _medios != null,
          onCambio: () => setState(() {}),
          // Lo que falta, sin contar lo ya escrito en ese campo
          onTodo: () => setState(
            () => MontoCampo.escribir(campo, _falta + MontoCampo.valor(campo)),
          ),
        ),
        const SizedBox(height: 12),
      ],
      VisitaCuenta(
        total: widget.venta.total,
        devuelto: _montoDevuelto,
        otros: _otros,
        cobrado: _cobrado,
      ),
    ];
  }
}
