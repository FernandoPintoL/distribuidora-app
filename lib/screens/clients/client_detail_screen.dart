import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_colors.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/notificaciones/notificacion_tile.dart';
import '../../widgets/widgets.dart';
import '../chofer/marcar_visita_screen.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/entrega_piezas.dart';
import 'client_form_screen.dart';
import 'client_map_screen.dart';
import 'direccion_form_screen_for_client.dart';
import 'widgets/change_password_modal.dart';
import 'widgets/cliente_cabecera.dart';
import 'widgets/direcciones_tab_widget.dart';
import 'widgets/info_tab_widget.dart';
import 'widgets/visitas_tab_widget.dart';

/// Detalle de un cliente: sus datos, sus direcciones y sus visitas.
class ClientDetailScreen extends StatefulWidget {
  final Client client;

  const ClientDetailScreen({super.key, required this.client});

  @override
  State<ClientDetailScreen> createState() => _ClientDetailScreenState();
}

class _ClientDetailScreenState extends State<ClientDetailScreen>
    with SingleTickerProviderStateMixin {
  static const _tabInformacion = 0;
  static const _tabDirecciones = 1;
  static const _tabVisitas = 2;

  late final _tabs = TabController(length: 3, vsync: this)
    ..addListener(_alCambiarTab);

  /// Al abrir, lo que traía la lista; después, los datos completos.
  late Client _cliente = widget.client;
  String? _error;

  /// Se está borrando el cliente o cambiando una dirección.
  bool _ocupado = false;

  /// null = aún no se cargaron.
  List<VisitaPreventistaCliente>? _visitas;
  String? _errorVisitas;
  bool _hayMasVisitas = false;
  bool _cargandoVisitas = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _alCambiarTab() {
    if (!mounted) return;
    setState(() {});
    if (_tabs.index == _tabVisitas && _visitas == null) _cargarVisitas();
  }

  Future<void> _cargar() async {
    final clientes = context.read<ClientProvider>();
    final cliente = await clientes.getClient(widget.client.id);
    if (!mounted) return;
    setState(() {
      _cliente = cliente ?? _cliente;
      _error = cliente == null
          ? clientes.errorMessage ?? 'Error de conexión'
          : null;
    });
    if (cliente == null) _avisar('No se pudieron actualizar los datos');
  }

  /// Desde la primera página o, con [mas], la siguiente.
  Future<void> _cargarVisitas({bool mas = false}) async {
    if (_cargandoVisitas) return;
    setState(() {
      _cargandoVisitas = true;
      _errorVisitas = null;
    });
    final visitas = context.read<VisitaProvider>();
    await visitas.cargarVisitas(refresh: !mas, clienteId: widget.client.id);
    if (!mounted) return;
    final error = visitas.errorMessage;
    setState(() {
      _cargandoVisitas = false;
      _errorVisitas = error;
      if (error == null) {
        // La lista del provider la comparten otras pantallas
        _visitas = List.of(visitas.visitas);
        _hayMasVisitas = visitas.hasMorePages;
      }
    });
    if (error != null && _visitas != null) {
      _avisar('No se pudieron cargar las visitas');
    }
  }

  void _avisar(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  Future<T?> _abrir<T>(Widget pantalla) =>
      Navigator.push<T>(context, MaterialPageRoute(builder: (_) => pantalla));

  Future<void> _editar() async {
    final editado = await _abrir(ClientFormScreen(client: _cliente));
    if (editado == true && mounted) await _cargar();
  }

  Future<void> _marcarVisita() async {
    final marcada = await _abrir(MarcarVisitaScreen(cliente: _cliente));
    if (marcada != true || !mounted) return;
    // Si aún no se abrió la pestaña, se cargan al abrirla
    if (_visitas != null || _tabs.index == _tabVisitas) await _cargarVisitas();
  }

  Future<void> _actualizarUsuario() async {
    final actualizado = await ChangePasswordModal.show(context, _cliente);
    if (!actualizado || !mounted) return;
    _avisar('Usuario actualizado');
    await _cargar();
  }

  Future<void> _eliminarCliente() async {
    final confirmado = await confirmarEliminacion(
      context,
      titulo: '¿Eliminar este cliente?',
      texto: _cliente.nombre,
      accion: 'Eliminar',
    );
    if (!confirmado || !mounted) return;
    final clientes = context.read<ClientProvider>();
    final avisos = ScaffoldMessenger.of(context);
    setState(() => _ocupado = true);
    final eliminado = await clientes.deleteClient(_cliente.id);
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (eliminado) {
      Navigator.pop(context);
      avisos.showSnackBar(const SnackBar(content: Text('Cliente eliminado')));
    } else {
      _avisar(clientes.errorMessage ?? 'No se pudo eliminar el cliente');
    }
  }

  /// Agrega una dirección o, con [direccion], la corrige.
  Future<void> _abrirDireccion([ClientAddress? direccion]) async {
    final guardada = await _abrir(
      DireccionFormScreenForClient(clientId: _cliente.id, direccion: direccion),
    );
    if (guardada == true && mounted) await _cargar();
  }

  Future<void> _cambiarDireccion(
    Future<bool> Function(ClientProvider clientes) accion, {
    required String bien,
    required String mal,
  }) async {
    final clientes = context.read<ClientProvider>();
    setState(() => _ocupado = true);
    final listo = await accion(clientes);
    if (!mounted) return;
    _avisar(listo ? bien : clientes.errorMessage ?? mal);
    if (listo) await _cargar();
    if (mounted) setState(() => _ocupado = false);
  }

  Future<void> _usarComoPrincipal(int direccionId) => _cambiarDireccion(
    (clientes) => clientes.setPrincipalAddress(_cliente.id, direccionId),
    bien: 'Dirección principal cambiada',
    mal: 'No se pudo cambiar la dirección principal',
  );

  Future<void> _eliminarDireccion(ClientAddress direccion) async {
    final calle = direccion.direccion?.trim() ?? '';
    final confirmado = await confirmarEliminacion(
      context,
      titulo: '¿Eliminar esta dirección?',
      texto: calle.isEmpty ? 'Dirección sin completar' : calle,
      accion: 'Eliminar',
    );
    if (!confirmado || !mounted) return;
    await _cambiarDireccion(
      (clientes) => clientes.deleteClientAddress(_cliente.id, direccion.id!),
      bien: 'Dirección eliminada',
      mal: 'No se pudo eliminar la dirección',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomGradientAppBar(
        title: 'Cliente',
        actions: [
          PopupMenuButton<VoidCallback>(
            enabled: !_ocupado,
            tooltip: 'Más opciones',
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onSelected: (accion) => accion(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: _actualizarUsuario,
                child: const _Opcion(Icons.lock_outline, 'Actualizar usuario'),
              ),
              PopupMenuItem(
                value: _eliminarCliente,
                child: const _Opcion(
                  Icons.delete_outline,
                  'Eliminar cliente',
                  peligro: true,
                ),
              ),
            ],
          ),
        ],
      ),
      body: NestedScrollView(
        headerSliverBuilder: (_, _) => [
          SliverToBoxAdapter(
            child: ClienteCabecera(
              _cliente,
              onVisita: _marcarVisita,
              onMapa: () => _abrir(ClientMapScreen(client: _cliente)),
            ),
          ),
        ],
        // Las pestañas van con el contenido: quedan fijas arriba al bajar
        body: Column(
          children: [
            Material(
              color: Theme.of(context).primaryColor,
              child: TabBar(
                controller: _tabs,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                indicatorColor: AppColors.secondaryLight,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                labelStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
                tabs: const [
                  _Pestana('Información'),
                  _Pestana('Direcciones'),
                  _Pestana('Visitas'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  InfoTabWidget(cliente: _cliente, onRefresh: _cargar),
                  DireccionesTabWidget(
                    direcciones: _cliente.direcciones,
                    error: _error,
                    ocupado: _ocupado,
                    onRefresh: _cargar,
                    onReintentar: () {
                      setState(() => _error = null);
                      _cargar();
                    },
                    onEditar: _abrirDireccion,
                    onEliminar: _eliminarDireccion,
                    onUsarComoPrincipal: _usarComoPrincipal,
                  ),
                  VisitasTabWidget(
                    visitas: _visitas,
                    error: _errorVisitas,
                    hayMas: _hayMasVisitas,
                    cargandoMas: _cargandoVisitas,
                    ventanas: _cliente.ventanasEntrega ?? const [],
                    onRefresh: _cargarVisitas,
                    onCargarMas: () => _cargarVisitas(mas: true),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: switch (_tabs.index) {
        _tabInformacion => BarraAccion(
          texto: 'Editar cliente',
          ocupado: _ocupado,
          onTap: _editar,
        ),
        _tabDirecciones => BarraAccion(
          texto: 'Agregar dirección',
          ocupado: _ocupado,
          onTap: _abrirDireccion,
        ),
        _ => BarraAccion(
          texto: 'Marcar visita',
          ocupado: _ocupado,
          onTap: _marcarVisita,
        ),
      },
    );
  }
}

/// Nombre de una pestaña; se achica si no entra.
class _Pestana extends StatelessWidget {
  final String nombre;

  const _Pestana(this.nombre);

  @override
  Widget build(BuildContext context) => Tab(
    child: FittedBox(fit: BoxFit.scaleDown, child: Text(nombre)),
  );
}

class _Opcion extends StatelessWidget {
  final IconData icono;
  final String texto;
  final bool peligro;

  const _Opcion(this.icono, this.texto, {this.peligro = false});

  @override
  Widget build(BuildContext context) {
    final color = peligro ? Theme.of(context).colorScheme.error : null;
    return Row(
      children: [
        Icon(icono, size: 20, color: color ?? HomeEstilo.acento(context)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(texto, style: TextStyle(color: color)),
        ),
      ],
    );
  }
}
