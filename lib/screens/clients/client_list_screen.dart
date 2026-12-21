import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_colors.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/pedido_service.dart' show PersonasParaFiltrar;
import '../../utils/phone_utils.dart';
import '../../widgets/widgets.dart';
import '../chofer/marcar_visita_screen.dart';
import '../cliente/widgets/home/filtro_chip.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/pedidos_filtros.dart';
import '../perfil/widgets/dialogs/logout_dialog.dart';
import '../products/widgets/catalogo_filtros.dart';
import '../products/widgets/catalogo_grilla.dart';
import 'client_detail_screen.dart';
import 'client_form_screen.dart';
import 'client_map_screen.dart';
import 'widgets/client_list_item.dart';

/// Clientes, con buscador y filtros por estado, localidad, preventista y
/// quién lo registró.
class ClientListScreen extends StatefulWidget {
  /// Dentro de las pestañas del inicio: la barra superior la pone el inicio y
  /// los clientes se cargan recién al abrir la pestaña.
  final bool enTab;

  const ClientListScreen({super.key, this.enTab = false});

  @override
  State<ClientListScreen> createState() => ClientListScreenState();
}

class ClientListScreenState extends State<ClientListScreen> {
  static const _porPagina = 20;

  final _busquedaController = TextEditingController();
  final _busquedaFocus = FocusNode();
  final _scroll = ScrollController();
  late final ClientProvider _provider = context.read<ClientProvider>();
  Timer? _espera;

  String _busqueda = '';
  bool? _activos; // null = todos
  Localidad? _localidad;
  PedidosPersonas _quien = (preventista: null, creador: null);

  /// Para elegir preventista y creador; null = aún no se cargaron.
  PersonasParaFiltrar? _personas;

  bool _iniciado = false;
  bool _cargando = false;

  /// Cambió la búsqueda o un filtro durante una carga: hay que repetirla.
  bool _repetir = false;

  bool get _filtrado =>
      _busqueda.isNotEmpty ||
      _activos != null ||
      _localidad != null ||
      _quien.preventista != null ||
      _quien.creador != null;

  @override
  void initState() {
    super.initState();
    _busquedaController.addListener(_alEscribir);
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 400) _cargarMas();
    });
    if (!widget.enTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) => cargarSiHaceFalta());
    }
  }

  @override
  void dispose() {
    _espera?.cancel();
    _busquedaController.dispose();
    _busquedaFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Primera carga, al abrir la pestaña.
  void cargarSiHaceFalta() {
    if (mounted && !_iniciado) _cargar();
  }

  Future<void> _cargar() async {
    if (_cargando) {
      _repetir = true;
      return;
    }
    // Para mostrar los nombres de los filtros elegidos
    if (!_iniciado) _cargarPersonas();
    _iniciado = true;
    setState(() => _cargando = true);
    do {
      _repetir = false;
      await _pedir(1);
    } while (_repetir && mounted);
    if (mounted) setState(() => _cargando = false);
  }

  Future<void> _cargarMas() async {
    if (_cargando || !_provider.hasMorePages || _provider.clients.isEmpty) {
      return;
    }
    setState(() => _cargando = true);
    await _pedir(_provider.currentPage + 1);
    if (!mounted) return;
    setState(() => _cargando = false);
    if (_repetir) _cargar();
  }

  Future<void> _pedir(int pagina) => _provider.loadClients(
    page: pagina,
    perPage: _porPagina,
    append: pagina > 1,
    search: _busqueda.isEmpty ? null : _busqueda,
    active: _activos,
    localidadId: _localidad?.id,
    preventistaId: _quien.preventista,
    creadorId: _quien.creador,
    // "Todos" son activos e inactivos
    incluirInactivos: true,
  );

  Future<PersonasParaFiltrar?> _cargarPersonas() async {
    final personas = _personas ?? await _provider.personasParaFiltrar();
    if (mounted && personas != null && _personas == null) {
      setState(() => _personas = personas);
    }
    return personas;
  }

  /// Busca solo, al dejar de escribir.
  void _alEscribir() {
    _espera?.cancel();
    if (_busquedaController.text.trim() == _busqueda) return;
    _espera = Timer(const Duration(milliseconds: 500), _buscar);
  }

  void _buscar() {
    _espera?.cancel();
    final texto = _busquedaController.text.trim();
    if (!mounted || texto == _busqueda) return;
    _busqueda = texto;
    _cargar();
  }

  void _filtrar({
    required bool? activos,
    required Localidad? localidad,
    PedidosPersonas? quien,
  }) {
    _activos = activos;
    _localidad = localidad;
    if (quien != null) setState(() => _quien = quien);
    _cargar();
  }

  void _quitarFiltros() {
    _busqueda = '';
    _busquedaController.clear();
    _filtrar(
      activos: null,
      localidad: null,
      quien: (preventista: null, creador: null),
    );
  }

  Future<void> _elegirLocalidad() async {
    if (_provider.localidades.isEmpty) await _provider.loadLocalidades();
    if (!mounted) return;
    final localidades = _provider.localidades;
    if (localidades.isEmpty) {
      _avisar('No se pudieron cargar las localidades');
      return;
    }

    // El id 0 es "Todas": null es haber cerrado sin elegir
    final id = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).cardColor,
      builder: (hoja) {
        Widget opcion(int id, String nombre) {
          final elegida = id == (_localidad?.id ?? 0);
          final acento = HomeEstilo.acento(hoja);
          return ListTile(
            onTap: () => Navigator.pop(hoja, id),
            selected: elegida,
            selectedColor: acento,
            title: Text(
              nombre,
              style: TextStyle(
                fontSize: 15,
                fontWeight: elegida ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            trailing: elegida ? Icon(Icons.check, color: acento) : null,
          );
        }

        return SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  'Localidad',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
              opcion(0, 'Todas'),
              for (final l in localidades) opcion(l.id, l.nombre),
            ],
          ),
        );
      },
    );
    if (id == null || !mounted) return;
    _filtrar(
      activos: _activos,
      localidad: localidades.where((l) => l.id == id).firstOrNull,
    );
  }

  Future<void> _abrir(Widget pantalla) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => pantalla));

  Future<void> _editar(Client cliente) async {
    final editado = await Navigator.pushNamed(
      context,
      '/client-form',
      arguments: cliente,
    );
    if (editado == true && mounted) _cargar();
  }

  void _avisar(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.enTab
          ? null
          : CustomGradientAppBar(
              title: 'Clientes',
              actions: [
                const NotificationBadgeAction(),
                // Es el inicio de los roles que no tienen uno propio
                if (!Navigator.canPop(context))
                  LogoutAction(onLogout: () => LogoutDialog.show(context)),
              ],
            ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CatalogoBuscador(
            controller: _busquedaController,
            focusNode: _busquedaFocus,
            hint: 'Nombre, código o teléfono',
            onBuscar: _buscar,
            onLimpiar: () {
              _busquedaController.clear();
              _buscar();
            },
            accion: TextButton.icon(
              onPressed: () => _abrir(const ClientFormScreen()),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.secondaryLight,
                minimumSize: const Size(0, 48),
              ),
              icon: const Icon(Icons.person_add_alt_1, size: 22),
              label: const Text('Nuevo'),
            ),
          ),
          _buildFiltros(),
          Expanded(
            child: Consumer<ClientProvider>(
              builder: (_, provider, _) => _buildLista(provider),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFiltros() {
    final localidad = _localidad;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildEstados(localidad),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 6),
          child: PersonasFiltro(
            elegidas: _quien,
            personas: _personas,
            cargar: _cargarPersonas,
            onCambio: (quien) =>
                _filtrar(activos: _activos, localidad: localidad, quien: quien),
          ),
        ),
      ],
    );
  }

  Widget _buildEstados(Localidad? localidad) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
      child: Row(
        children: [
          for (final (nombre, activos, color) in const [
            ('Todos', null, null),
            ('Activos', true, Color(0xFF16A34A)),
            ('Inactivos', false, Color(0xFFDC2626)),
          ])
            FiltroChip(
              nombre: nombre,
              activo: _activos == activos,
              color: color,
              onTap: () => _filtrar(activos: activos, localidad: localidad),
            ),
          FiltroChip(
            nombre: localidad?.nombre ?? 'Localidad',
            activo: localidad != null,
            icono: Icons.expand_more,
            onTap: _elegirLocalidad,
          ),
        ],
      ),
    );
  }

  Widget _buildLista(ClientProvider provider) {
    final clientes = provider.clients;
    final acento = HomeEstilo.acento(context);

    if (clientes.isEmpty) {
      if (_cargando || !_iniciado) {
        return Center(child: CircularProgressIndicator(color: acento));
      }
      if (provider.errorMessage != null) {
        return CatalogoMensaje(
          icono: Icons.cloud_off_outlined,
          titulo: 'No se pudieron cargar los clientes',
          detalle: 'Revisa tu internet e intenta de nuevo',
          accion: 'Reintentar',
          onAccion: _cargar,
        );
      }
      return CatalogoMensaje(
        icono: Icons.people_outline,
        titulo: 'No hay clientes',
        detalle: _filtrado
            ? 'Prueba con otra búsqueda o quita los filtros'
            : null,
        accion: _filtrado ? 'Quitar filtros' : 'Actualizar',
        onAccion: _filtrado ? _quitarFiltros : _cargar,
      );
    }

    return RefreshIndicator(
      onRefresh: _cargar,
      color: acento,
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: clientes.length + 2,
        itemBuilder: (_, i) {
          if (i == 0) return _buildTotal(provider.totalItems);
          if (i > clientes.length) return _buildPie(provider);
          final cliente = clientes[i - 1];
          final telefono = cliente.telefono?.trim() ?? '';
          return ClientListItem(
            key: ValueKey(cliente.id),
            client: cliente,
            onTap: () => _abrir(ClientDetailScreen(client: cliente)),
            onEdit: () => _editar(cliente),
            onMarcarVisita: () => _abrir(MarcarVisitaScreen(cliente: cliente)),
            onViewMap: () => _abrir(ClientMapScreen(client: cliente)),
            onCall: telefono.isEmpty
                ? null
                : () => PhoneUtils.llamarCliente(context, telefono),
            onWhatsApp: telefono.isEmpty
                ? null
                : () => PhoneUtils.enviarWhatsApp(context, telefono),
          );
        },
      ),
    );
  }

  Widget _buildTotal(int total) => SizedBox(
    height: MediaQuery.textScalerOf(context).scale(20) + 20,
    child: Padding(
      padding: const EdgeInsets.only(left: 16, right: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              total == 1 ? '1 cliente' : '$total clientes',
              style: TextStyle(
                fontSize: 14,
                color: HomeEstilo.textoSuave(context),
              ),
            ),
          ),
          if (_filtrado)
            TextButton(
              onPressed: _quitarFiltros,
              style: TextButton.styleFrom(
                foregroundColor: HomeEstilo.acento(context),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Quitar filtros'),
            ),
        ],
      ),
    ),
  );

  /// Al final: la carga de más clientes, o cómo seguir si falló.
  Widget _buildPie(ClientProvider provider) {
    if (!provider.hasMorePages) return const SizedBox.shrink();
    final acento = HomeEstilo.acento(context);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Center(
        child: _cargando
            ? CircularProgressIndicator(color: acento)
            : TextButton(
                onPressed: _cargarMas,
                style: TextButton.styleFrom(foregroundColor: acento),
                child: const Text('Ver más clientes'),
              ),
      ),
    );
  }
}
