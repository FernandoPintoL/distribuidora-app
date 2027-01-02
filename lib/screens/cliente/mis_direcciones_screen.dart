import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../clients/direccion_form_screen_for_client.dart';
import '../pedidos/widgets/direccion_widget.dart';
import '../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../pedidos/widgets/pedido_piezas.dart';
import '../products/widgets/catalogo_grilla.dart';
import 'widgets/home/home_estilo.dart';

/// Direcciones de entrega del cliente: corregirlas y elegir la principal.
/// Por ahora solo la empresa las agrega o elimina.
class MisDireccionesScreen extends StatefulWidget {
  const MisDireccionesScreen({super.key});

  @override
  State<MisDireccionesScreen> createState() => _MisDireccionesScreenState();
}

class _MisDireccionesScreenState extends State<MisDireccionesScreen> {
  Client? _cliente;
  String? _error;

  /// Se está cambiando la principal.
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final clientes = context.read<ClientProvider>();
    final carrito = context.read<CarritoProvider>();
    final cliente = await clientes.getClientPerfil();
    if (!mounted) return;
    setState(() {
      _cliente = cliente ?? _cliente;
      _error = cliente == null
          ? clientes.errorMessage ?? 'Error de conexión'
          : null;
    });
    if (cliente == null) {
      // Sin datos previos, el error ocupa la pantalla
      if (_cliente != null) _avisar('No se pudieron actualizar los datos');
    } else if (carrito.clienteSeleccionado?.id == cliente.id) {
      // El próximo pedido ofrece las direcciones que guarda el carrito
      carrito.setClienteSeleccionado(cliente);
    }
  }

  void _avisar(String mensaje) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  Future<void> _editar(int clienteId, ClientAddress direccion) async {
    final guardada = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DireccionFormScreenForClient(
          clientId: clienteId,
          direccion: direccion,
        ),
      ),
    );
    if (guardada == true && mounted) await _cargar();
  }

  Future<void> _usarComoPrincipal(int clienteId, int direccionId) async {
    setState(() => _ocupado = true);
    final listo = await context.read<ClientProvider>().setPrincipalAddress(
      clienteId,
      direccionId,
    );
    if (!mounted) return;
    _avisar(
      listo
          ? 'Ahora es tu dirección principal'
          : 'No se pudo cambiar la dirección principal',
    );
    if (listo) await _cargar();
    if (mounted) setState(() => _ocupado = false);
  }

  @override
  Widget build(BuildContext context) {
    final cliente = _cliente;
    final error = _error;

    return Scaffold(
      appBar: const CustomGradientAppBar(title: 'Mis direcciones'),
      body: cliente != null
          ? _buildLista(cliente)
          : error != null
          ? CatalogoMensaje(
              icono: Icons.cloud_off_outlined,
              titulo: 'No se pudieron cargar tus direcciones',
              detalle: error,
              accion: 'Reintentar',
              onAccion: () {
                setState(() => _error = null);
                _cargar();
              },
            )
          : Center(
              child: CircularProgressIndicator(
                color: HomeEstilo.acento(context),
              ),
            ),
    );
  }

  Widget _buildLista(Client cliente) {
    final todas = cliente.direcciones ?? const <ClientAddress>[];
    if (todas.isEmpty) {
      return CatalogoMensaje(
        icono: Icons.location_off_outlined,
        titulo: 'Aún no tienes direcciones',
        detalle: 'Comunícate con la empresa para que registre la tuya',
        accion: 'Actualizar',
        onAccion: _cargar,
      );
    }
    final direcciones = [
      ...todas.where((d) => d.esPrincipal),
      ...todas.where((d) => !d.esPrincipal),
    ];

    return RefreshIndicator(
      onRefresh: _cargar,
      color: HomeEstilo.acento(context),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: direcciones.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) => _buildDireccion(cliente.id, direcciones[i]),
      ),
    );
  }

  Widget _buildDireccion(int clienteId, ClientAddress direccion) {
    final acento = HomeEstilo.acento(context);
    final principal = direccion.esPrincipal;
    final estilo = TextButton.styleFrom(foregroundColor: acento);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                principal ? Icons.home_outlined : Icons.location_on_outlined,
                color: acento,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (principal) ...[
                      const EstadoEtiqueta('Principal', '#16A34A'),
                      const SizedBox(height: 6),
                    ],
                    DireccionTexto(direccion),
                    if (!direccion.tienePunto) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Falta marcarla en el mapa',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: PedidoAviso.rojo(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            children: [
              TextButton(
                onPressed: _ocupado
                    ? null
                    : () => _editar(clienteId, direccion),
                style: estilo,
                child: const Text('Editar'),
              ),
              if (!principal && direccion.id != null)
                TextButton(
                  onPressed: _ocupado
                      ? null
                      : () => _usarComoPrincipal(clienteId, direccion.id!),
                  style: estilo,
                  child: const Text('Usar como principal'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
