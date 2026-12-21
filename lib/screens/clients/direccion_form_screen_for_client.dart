import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../config/app_colors.dart';
import '../../providers/providers.dart';
import '../../widgets/direccion_form_widget.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/entrega_piezas.dart';
import '../pedidos/widgets/pedido_piezas.dart';

/// Agrega o corrige una dirección de entrega. La usan el cliente, con las
/// suyas, y el preventista. Devuelve true si se guardó.
class DireccionFormScreenForClient extends StatefulWidget {
  final int clientId;
  final ClientAddress? direccion;

  const DireccionFormScreenForClient({
    super.key,
    required this.clientId,
    this.direccion,
  });

  @override
  State<DireccionFormScreenForClient> createState() =>
      _DireccionFormScreenForClientState();
}

class _DireccionFormScreenForClientState
    extends State<DireccionFormScreenForClient> {
  final _formKey = GlobalKey<FormState>();
  late final _direccion = TextEditingController(
    text: widget.direccion?.direccion ?? '',
  );
  late final _observaciones = TextEditingController(
    text: widget.direccion?.observaciones ?? '',
  );
  late bool _esPrincipal = widget.direccion?.esPrincipal ?? false;
  late double? _latitud = _punto?.latitud;
  late double? _longitud = _punto?.longitud;
  late int? _localidadId = widget.direccion?.localidadId;
  bool _guardando = false;
  String? _error;

  /// La dirección, si ya está marcada en el mapa.
  ClientAddress? get _punto =>
      widget.direccion?.tienePunto == true ? widget.direccion : null;

  @override
  void dispose() {
    _direccion.dispose();
    _observaciones.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _guardando = true;
      _error = null;
    });

    final clientes = context.read<ClientProvider>();
    final anterior = widget.direccion;
    final observaciones = _observaciones.text.trim();
    final bien = anterior == null
        ? await clientes.createClientAddress(
            widget.clientId,
            direccion: _direccion.text.trim(),
            observaciones: observaciones.isEmpty ? null : observaciones,
            esPrincipal: _esPrincipal,
            latitud: _latitud,
            longitud: _longitud,
            localidadId: _localidadId,
          )
        : await clientes.updateClientAddress(
            widget.clientId,
            anterior.id!,
            direccion: _direccion.text.trim(),
            // Vacías también se mandan: si no, no se podrían borrar
            observaciones: observaciones,
            esPrincipal: _esPrincipal,
            latitud: _latitud,
            longitud: _longitud,
            localidadId: _localidadId,
          );
    if (!mounted) return;

    if (!bien) {
      setState(() {
        _guardando = false;
        _error = clientes.errorMessage ?? 'Inténtalo de nuevo.';
      });
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          anterior == null ? 'Dirección agregada' : 'Dirección actualizada',
        ),
      ),
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final editando = widget.direccion != null;
    final error = _error;

    return Scaffold(
      appBar: CustomGradientAppBar(
        title: editando ? 'Editar dirección' : 'Nueva dirección',
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DireccionFormWidget(
                direccionController: _direccion,
                observacionesController: _observaciones,
                initialLatitude: _latitud,
                initialLongitude: _longitud,
                initialLocalidadId: _localidadId,
                onLocationChanged: (lat, lng) => setState(() {
                  _latitud = lat;
                  _longitud = lng;
                }),
                onLocalidadChanged: (id) => setState(() => _localidadId = id),
              ),
              // La principal deja de serlo al elegir otra, no desde aquí
              if (widget.direccion?.esPrincipal != true) ...[
                const SizedBox(height: 16),
                Material(
                  color: Theme.of(context).cardColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(HomeEstilo.radio),
                    side: BorderSide(color: HomeEstilo.borde(context)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SwitchListTile(
                    value: _esPrincipal,
                    onChanged: _guardando
                        ? null
                        : (valor) => setState(() => _esPrincipal = valor),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    activeTrackColor: AppColors.secondaryLight,
                    activeThumbColor: AppColors.primaryDark,
                    title: const Text(
                      'Dirección principal',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'La que aparece elegida en cada pedido',
                      style: TextStyle(
                        fontSize: 13,
                        color: HomeEstilo.textoSuave(context),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: PedidoAviso(
                icono: Icons.error_outline,
                titulo: 'No se pudo guardar la dirección',
                texto: error,
                color: PedidoAviso.rojo(context),
              ),
            ),
          BarraAccion(
            texto: 'Guardar dirección',
            ocupado: _guardando,
            onTap: _guardar,
          ),
        ],
      ),
    );
  }
}
