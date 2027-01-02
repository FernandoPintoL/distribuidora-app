import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/app_colors.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/api_service.dart';
import '../../services/datetime_util_service.dart';
import '../../services/estados_helpers.dart';
import '../../services/print_service.dart';
import '../../services/role_based_router.dart';
import '../cliente/widgets/home/home_estilo.dart';
import 'helpers/estado_cliente.dart';
import 'pedidos_historial_screen.dart';
import 'widgets/pedido_piezas.dart';
import 'widgets/recorrido_pedido.dart';
import 'widgets/resumen_piezas.dart' show ResumenTitulo;

/// Confirmación después de crear un pedido o guardar cambios en una proforma.
class PedidoCreadoScreen extends StatefulWidget {
  final Pedido pedido;
  final bool esActualizacion;

  const PedidoCreadoScreen({
    super.key,
    required this.pedido,
    this.esActualizacion = false,
  });

  @override
  State<PedidoCreadoScreen> createState() => _PedidoCreadoScreenState();
}

class _PedidoCreadoScreenState extends State<PedidoCreadoScreen> {
  /// Hay un documento preparándose: evita pedirlo dos veces.
  bool _ocupado = false;

  Pedido get _pedido => widget.pedido;

  late final bool _esCliente = RoleBasedRouter.hasRole(
    context.read<AuthProvider>().user,
    'cliente',
  );

  String get _documento => _esCliente ? 'Pedido' : 'Proforma';

  String get _urlProforma => '${ApiService().baseUrl}/proformas/${_pedido.id}';

  String _urlPdf(String accion) =>
      '$_urlProforma/imprimir?formato=TICKET_80&accion=$accion';

  void _avisar(String mensaje) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  /// Corre [tarea] y avisa con [error] si devuelve false o falla.
  Future<void> _hacer(Future<bool> Function() tarea, String error) async {
    setState(() => _ocupado = true);
    var bien = false;
    try {
      bien = await tarea();
    } catch (e) {
      debugPrint('❌ [PedidoCreado] $error: $e');
    }
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (!bien) _avisar(error);
  }

  Future<void> _descargarPdf() => _hacer(
    () => PrintService().downloadDocument(
      documentoId: _pedido.id,
      documentType: PrintDocumentType.proforma,
      format: PrintFormat.ticket80,
    ),
    'No se pudo descargar el PDF',
  );

  Future<void> _descargarImagen() => _hacer(() async {
    final archivo = await PrintService().downloadImage(
      imageUrl:
          '$_urlProforma/descargar-imagen?formato=jpeg&dpi=150&quality=85',
      nombreArchivo:
          'proforma_${_pedido.numero}_${DateTime.now().millisecondsSinceEpoch}.jpeg',
      showShareDialog: true,
    );
    return archivo != null;
  }, 'No se pudo descargar la imagen');

  Future<void> _verEnNavegador() => _hacer(
    () => launchUrl(
      Uri.parse(_urlPdf('stream')),
      mode: LaunchMode.externalApplication,
    ),
    'No se pudo abrir el navegador',
  );

  Future<void> _compartir() => _hacer(() async {
    await Share.share(
      '$_documento: ${_pedido.numero}\n\nDescargar PDF: ${_urlPdf('compartir')}',
      subject: '$_documento ${_pedido.numero}',
    );
    return true;
  }, 'No se pudo compartir');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            _buildCabecera(),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildDatos(),
                  const SizedBox(height: 12),
                  if (!_esCliente || widget.esActualizacion) _buildAviso(),
                  if (_esCliente) ...[
                    const ResumenTitulo('Qué sigue'),
                    RecorridoPedido(
                      estado: EstadoCliente.dePedido(_pedido),
                      pedidoId: _pedido.id,
                      pedidoFecha: _pedido.fechaCreacion,
                      compraId: EstadoCliente.compraDe(_pedido),
                      retiro: _pedido.tipoEntrega == 'PICKUP',
                    ),
                  ],
                  const SizedBox(height: 24),
                  const Text(
                    'Comprobante',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  _buildDocumentos(),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBotones(),
    );
  }

  Widget _buildCabecera() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        24,
        MediaQuery.paddingOf(context).top + 32,
        24,
        32,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppColors.secondaryLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 44,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            widget.esActualizacion ? 'Cambios guardados' : '¡Pedido enviado!',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.esActualizacion
                ? (_esCliente
                      ? 'Tu pedido quedó actualizado'
                      : 'La proforma quedó actualizada')
                : 'Ya recibimos el pedido',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildDatos() {
    final fecha = (_pedido.fechaEntregaSolicitada ?? _pedido.fechaProgramada)
        ?.toLocal();
    final hora = _pedido.horaEntregaSolicitada ?? '';
    final filas = [
      (_esCliente ? 'Pedido' : 'Folio', PedidoDatos.texto('#${_pedido.id}')),
      // El cliente lo ve en el recorrido
      if (!_esCliente) ('Estado', _buildEstado()),
      if (fecha != null)
        (
          _pedido.tipoEntrega == 'PICKUP' ? 'Retiro' : 'Entrega',
          PedidoDatos.texto(
            '${DateTimeUtilService.formatearFecha(fecha)}'
            '${hora.length >= 5 ? ', ${hora.substring(0, 5)}' : ''}',
          ),
        ),
      ('Total', PedidoDatos.total(context, _pedido.total)),
    ];

    return PedidoDatos(filas);
  }

  Widget _buildEstado() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _color(
              EstadosHelper.getEstadoColor(
                _pedido.estadoCategoria,
                _pedido.estadoCodigo,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(child: PedidoDatos.texto(_pedido.estadoNombre)),
      ],
    );
  }

  /// "#RRGGBB" o "#AARRGGBB".
  static Color _color(String hex) {
    final limpio = hex.replaceFirst('#', '');
    final valor = int.tryParse(
      limpio.length == 6 ? 'ff$limpio' : limpio,
      radix: 16,
    );
    return valor == null ? Colors.grey : Color(valor);
  }

  Widget _buildAviso() => PedidoAviso(
    texto: widget.esActualizacion
        ? 'Nuestro equipo revisará los cambios.'
        : 'Está pendiente de aprobación. Te avisaremos cuando lo '
              'aprobemos y esté listo para entregar.',
  );

  Widget _buildDocumentos() {
    final opciones = [
      (Icons.picture_as_pdf_outlined, 'PDF', _descargarPdf),
      (Icons.image_outlined, 'Imagen', _descargarImagen),
      (Icons.open_in_browser, 'Ver', _verEnNavegador),
      (Icons.share_outlined, 'Compartir', _compartir),
    ];
    final acento = HomeEstilo.acento(context);

    return Material(
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
        side: BorderSide(color: HomeEstilo.borde(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Opacity(
        opacity: _ocupado ? 0.4 : 1,
        child: Row(
          children: [
            for (final (icono, nombre, accion) in opciones)
              Expanded(
                child: InkWell(
                  onTap: _ocupado ? null : accion,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 14,
                    ),
                    child: Column(
                      children: [
                        Icon(icono, color: acento),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            nombre,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBotones() {
    const forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(10)),
    );
    const texto = TextStyle(fontSize: 15, fontWeight: FontWeight.w700);
    final acento = HomeEstilo.acento(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(top: BorderSide(color: HomeEstilo.borde(context))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: () => Navigator.pushNamedAndRemoveUntil(
                    context,
                    '/mis-pedidos',
                    (route) => route.isFirst,
                    // Que se vea el recién hecho, se entregue cuando se entregue
                    arguments: PedidosHistorialScreen.verTodos,
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.secondaryLight,
                    foregroundColor: AppColors.primaryDark,
                    shape: forma,
                  ),
                  child: const Text('Ver mis pedidos', style: texto),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: TextButton(
                  onPressed: () => Navigator.pushNamedAndRemoveUntil(
                    context,
                    '/',
                    (route) => false,
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: acento,
                    shape: forma,
                  ),
                  child: const Text('Volver al inicio', style: texto),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
