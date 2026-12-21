import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../utils/mapa_externo.dart';
import '../../utils/utils.dart';
import '../../widgets/widgets.dart';
import '../clients/widgets/cliente_foto.dart';
import '../clients/widgets/image_with_fallback.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/entrega_piezas.dart';
import '../pedidos/widgets/pedido_piezas.dart';
import '../pedidos/widgets/resumen_piezas.dart';
import '../products/widgets/rangos_precio.dart';
import '../visitas/widgets/orden_piezas.dart';
import 'mis_visitas_historial_screen.dart' show VisitaEstado;
import 'widgets/prestamo_piezas.dart';

/// Todo lo que se anotó de una visita.
class VisitaDetalleScreen extends StatelessWidget {
  final VisitaPreventistaCliente visita;

  const VisitaDetalleScreen({super.key, required this.visita});

  static String _cuando(DateTime fecha) =>
      '${diaRelativo(fecha)}, ${horaDe(fecha)}';

  @override
  Widget build(BuildContext context) {
    final observaciones = visita.observaciones?.trim() ?? '';
    final foto = visita.fotoLocal ?? '';
    final registrada = visita.createdAt;
    final corregida = visita.updatedAt;
    final tienePunto = visita.latitud != 0 || visita.longitud != 0;

    return Scaffold(
      appBar: const CustomGradientAppBar(title: 'Detalle de la visita'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildCliente(context),
            if (visita.motivoNoAtencion case final motivo?) ...[
              const SizedBox(height: 10),
              PedidoAviso(
                icono: Icons.cancel_outlined,
                titulo: 'No atendida',
                texto: motivo.label,
                color: PedidoAviso.rojo(context),
              ),
            ],
            const SizedBox(height: 10),
            visita.dentroVentanaHoraria
                ? PedidoAviso(
                    icono: Icons.check_circle_outline,
                    texto: 'Dentro del horario programado',
                    color: RangoEnCarrito.verde(context),
                  )
                : PedidoAviso(
                    icono: Icons.schedule,
                    texto: 'Fuera del horario programado',
                    color: PrestamoCuenta.naranja(context),
                  ),
            const ResumenTitulo('Datos de la visita'),
            PedidoDatos([
              for (final (nombre, valor) in [
                ('Fecha y hora', _cuando(visita.fechaHoraVisita)),
                ('Tipo', visita.tipoVisita.label),
                ('Preventista', visita.preventistaNombre),
                ('Registrada', registrada == null ? null : _cuando(registrada)),
                (
                  'Actualizada',
                  corregida == null || corregida == registrada
                      ? null
                      : _cuando(corregida),
                ),
                if (tienePunto)
                  (
                    'Ubicación',
                    '${visita.latitud.toStringAsFixed(6)}, '
                        '${visita.longitud.toStringAsFixed(6)}',
                  ),
              ])
                if (valor != null) (nombre, PedidoDatos.texto(valor)),
            ]),
            if (tienePunto) ...[
              const SizedBox(height: 10),
              BotonSuave(
                Icons.map_outlined,
                'Ver en el mapa',
                onTap: () =>
                    abrirEnMapa(context, visita.latitud, visita.longitud),
              ),
            ],
            if (observaciones.isNotEmpty) ...[
              const ResumenTitulo('Observaciones'),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: HomeEstilo.tarjeta(context),
                child: Text(
                  observaciones,
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
              ),
            ],
            if (foto.isNotEmpty) ...[
              const ResumenTitulo('Foto del local'),
              _buildFoto(context, foto),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCliente(BuildContext context) {
    final cliente = visita.cliente;
    final telefono = cliente?.telefono?.trim() ?? '';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: HomeEstilo.tarjeta(context),
      child: Row(
        children: [
          if (cliente != null) ...[
            ClienteFoto(cliente, lado: 64),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cliente?.nombre ?? 'Cliente eliminado',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (cliente?.codigoCliente case final codigo?)
                  Text(
                    codigo,
                    style: TextStyle(
                      fontSize: 13,
                      color: HomeEstilo.textoSuave(context),
                    ),
                  ),
                const SizedBox(height: 6),
                VisitaEstado(visita),
                if (telefono.isNotEmpty) PrestamoTelefono(telefono),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFoto(BuildContext context, String foto) {
    const alto = 220.0;
    Widget vacio(Widget centro) => Container(
      height: alto,
      color: HomeEstilo.fondoSuave(context),
      child: Center(child: centro),
    );

    return Semantics(
      button: true,
      label: 'Ver la foto completa',
      child: GestureDetector(
        onTap: () => verFotoCompleta(context, foto),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(HomeEstilo.radio),
          child: ImageWithFallback(
            urls: ImageUtils.buildMultipleImageUrls(foto),
            width: double.infinity,
            height: alto,
            fit: BoxFit.cover,
            fallbackWidget: vacio(const Text('No se pudo cargar la foto')),
            loadingWidget: vacio(const CircularProgressIndicator()),
          ),
        ),
      ),
    );
  }
}
