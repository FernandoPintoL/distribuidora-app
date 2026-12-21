import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../../config/app_urls.dart';
import '../../../models/models.dart';
import '../../../utils/phone_utils.dart';
import '../../../widgets/map_location_selector.dart';
import '../../../widgets/mapa_estatico.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../ventas/venta_detalle/cliente_avatar_widget.dart';
import 'direccion_widget.dart';

/// Botón secundario, con fondo suave.
class BotonSuave extends StatelessWidget {
  final IconData icono;
  final String texto;
  final VoidCallback? onTap;

  const BotonSuave(this.icono, this.texto, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    return TextButton.icon(
      onPressed: onTap,
      style: TextButton.styleFrom(
        minimumSize: const Size.fromHeight(44),
        foregroundColor: acento,
        backgroundColor: acento.withValues(alpha: 0.1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: Icon(icono, size: 20),
      label: Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

/// Barra inferior con la acción principal y, si hace falta, otra debajo.
class BarraAccion extends StatelessWidget {
  final String texto;
  final bool ocupado;
  final VoidCallback onTap;
  final (String, VoidCallback)? secundaria;

  const BarraAccion({
    super.key,
    required this.texto,
    required this.onTap,
    this.ocupado = false,
    this.secundaria,
  });

  @override
  Widget build(BuildContext context) {
    const forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(10)),
    );
    const estilo = TextStyle(fontSize: 15, fontWeight: FontWeight.w700);
    final otra = secundaria;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(top: BorderSide(color: HomeEstilo.borde(context))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton(
                onPressed: ocupado ? null : onTap,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: AppColors.secondaryLight,
                  foregroundColor: AppColors.primaryDark,
                  shape: forma,
                ),
                child: ocupado
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Text(texto, style: estilo),
              ),
              if (otra != null)
                TextButton(
                  onPressed: ocupado ? null : otra.$2,
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: HomeEstilo.acento(context),
                    shape: forma,
                  ),
                  child: Text(otra.$1, style: estilo),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Quién es el cliente y cómo contactarlo.
class ClienteTarjeta extends StatelessWidget {
  final String? nombre;
  final String? foto;
  final String? localidad;
  final String? telefono;

  const ClienteTarjeta({
    super.key,
    required this.nombre,
    required this.foto,
    required this.localidad,
    required this.telefono,
  });

  @override
  Widget build(BuildContext context) {
    final tel = telefono ?? '';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        children: [
          ClienteAvatarWidget(
            clienteNombre: nombre,
            clienteFotoPerfil: foto,
            clienteLocalidad: localidad,
          ),
          if (tel.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: BotonSuave(
                    Icons.phone_outlined,
                    'Llamar',
                    onTap: () => PhoneUtils.llamarCliente(context, tel),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BotonSuave(
                    Icons.chat_outlined,
                    'WhatsApp',
                    onTap: () => PhoneUtils.enviarWhatsApp(context, tel),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Cuándo y dónde se entrega.
class EntregaTarjeta extends StatelessWidget {
  final bool retiro;

  /// "Mañana, 15:00"; null si no se sabe.
  final String? cuando;
  final ClientAddress? direccion;

  /// Lo que se muestra en el mapa, con las coordenadas de [direccion].
  final MapLocation Function(double latitud, double longitud) enMapa;

  const EntregaTarjeta({
    super.key,
    required this.retiro,
    required this.cuando,
    required this.direccion,
    required this.enMapa,
  });

  static String? urlFoto(String? foto) =>
      foto == null || foto.isEmpty ? null : '${AppUrls.baseUrlImg}$foto';

  void _abrirMapa(BuildContext context, double latitud, double longitud) {
    final avisos = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      builder: (dialogo) => Scaffold(
        body: MapLocationSelector(
          initialLatitude: latitud,
          initialLongitude: longitud,
          additionalLocations: [enMapa(latitud, longitud)],
          onLocationSelected: (lat, lng, direccion) {
            Navigator.pop(dialogo);
            avisos.showSnackBar(
              SnackBar(content: Text(direccion ?? 'Ubicación: $lat, $lng')),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    final lugar = retiro ? null : direccion;
    final latitud = lugar?.latitud;
    final longitud = lugar?.longitud;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                retiro
                    ? Icons.storefront_outlined
                    : Icons.local_shipping_outlined,
                color: acento,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  cuando ?? 'Fecha por confirmar',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (lugar != null) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.location_on_outlined, color: acento),
                const SizedBox(width: 12),
                Expanded(child: DireccionTexto(lugar)),
              ],
            ),
            // El servidor manda 0, 0 cuando no hay punto en el mapa
            if (latitud != null &&
                longitud != null &&
                (latitud != 0 || longitud != 0)) ...[
              const SizedBox(height: 12),
              // Imagen fija: carga al instante; el mapa completo, al tocarla
              MapaEstatico(
                latitud: latitud,
                longitud: longitud,
                onTap: () => _abrirMapa(context, latitud, longitud),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
