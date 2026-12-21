import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../chofer/widgets/prestamo_piezas.dart' show avisarPrestamo;
import '../cliente/widgets/home/filtro_chip.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/entrega_piezas.dart' show BotonSuave;
import '../products/widgets/catalogo_grilla.dart';
import 'widgets/cuenta_piezas.dart';

enum _Filtro {
  porCobrar('Por cobrar', estado: 'PENDIENTE'),
  vencidas('Vencidas'),
  conPagos('Con pagos', estado: 'PARCIAL'),
  pagadas('Pagadas', estado: 'PAGADO'),
  todas('Todas');

  final String nombre;
  final String? estado;
  const _Filtro(this.nombre, {this.estado});

  int cuantas(ResumenCuentas resumen) => switch (this) {
    porCobrar => resumen.porCobrar,
    vencidas => resumen.vencidas,
    conPagos => resumen.conPagos,
    pagadas => resumen.pagadas,
    todas => resumen.total,
  };
}

/// Lo que deben los clientes: la deuda más atrasada primero.
class CuentasPorCobrarListScreen extends StatefulWidget {
  const CuentasPorCobrarListScreen({super.key});

  @override
  State<CuentasPorCobrarListScreen> createState() =>
      _CuentasPorCobrarListScreenState();
}

class _CuentasPorCobrarListScreenState
    extends State<CuentasPorCobrarListScreen> {
  final _busqueda = TextEditingController();
  Timer? _espera;
  _Filtro _filtro = _Filtro.porCobrar;

  /// Las del vencimiento; null = cualquiera.
  DateTimeRange? _fechas;

  /// Lo que se buscó, que puede no ser aún lo escrito.
  String _buscado = '';

  ResumenCuentas? _resumen;

  /// null = cargando.
  List<CuentaPorCobrar>? _cuentas;
  int _pagina = 1;
  bool _hayMas = false;
  bool _cargandoMas = false;
  String? _error;
  bool _errorMas = false;

  /// Para descartar una respuesta vieja si ya se cambiaron los filtros.
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _espera?.cancel();
    _busqueda.dispose();
    super.dispose();
  }

  Future<ApiResponse<PaginaCuentas>> _pedir(int pagina) =>
      context.read<CuentasPorCobrarProvider>().obtenerCuentas(
        pagina: pagina,
        estado: _filtro.estado,
        soloVencidas: _filtro == _Filtro.vencidas,
        busqueda: _buscado,
        desde: _fechas?.start,
        hasta: _fechas?.end,
        // De las ya pagadas interesan las últimas
        masAntiguasPrimero:
            _filtro != _Filtro.pagadas && _filtro != _Filtro.todas,
      );

  Future<void> _cargar() async {
    final pedido = ++_pedido;
    final respuesta = await _pedir(1);
    if (!mounted || pedido != _pedido) return;
    final pagina = respuesta.success ? respuesta.data : null;
    if (pagina == null && _cuentas != null) {
      // Se conserva lo que ya está en pantalla
      setState(() => _cargandoMas = false);
      avisarPrestamo(
        context,
        'No se pudo actualizar. ${respuesta.message}',
        error: true,
      );
      return;
    }
    setState(() {
      _error = pagina == null ? respuesta.message : null;
      _cuentas = pagina?.cuentas;
      _resumen = pagina?.resumen ?? _resumen;
      _hayMas = pagina?.hayMas ?? false;
      _pagina = 1;
      _cargandoMas = false;
      _errorMas = false;
    });
  }

  Future<void> _cargarMas() async {
    if (_cargandoMas || !_hayMas) return;
    final pedido = _pedido;
    setState(() {
      _cargandoMas = true;
      _errorMas = false;
    });
    final respuesta = await _pedir(_pagina + 1);
    if (!mounted || pedido != _pedido) return;
    final pagina = respuesta.success ? respuesta.data : null;
    setState(() {
      _cargandoMas = false;
      _errorMas = pagina == null;
      if (pagina == null) return;
      _pagina++;
      _hayMas = pagina.hayMas;
      final vistas = {for (final cuenta in _cuentas!) cuenta.id};
      _cuentas = [
        ..._cuentas!,
        for (final cuenta in pagina.cuentas)
          if (!vistas.contains(cuenta.id)) cuenta,
      ];
    });
  }

  /// Aplica un filtro y pide las cuentas de nuevo.
  void _filtrar(VoidCallback cambio) {
    _espera?.cancel();
    setState(() {
      cambio();
      _buscado = _busqueda.text.trim();
      _cuentas = null;
      _cargandoMas = false;
      _error = null;
    });
    _cargar();
  }

  void _alEscribir(String texto) {
    setState(() {}); // el botón de borrar
    _espera?.cancel();
    if (texto.trim() == _buscado) return;
    _espera = Timer(const Duration(milliseconds: 400), () => _filtrar(() {}));
  }

  Future<void> _elegirFechas() async {
    final fechas = await showDateRangePicker(
      context: context,
      initialDateRange: _fechas,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 2, 12, 31),
      currentDate: DateTime.now(),
      helpText: 'Cuentas que vencen entre',
    );
    if (fechas != null && mounted) _filtrar(() => _fechas = fechas);
  }

  void _abrir(CuentaPorCobrar cuenta) => Navigator.pushNamed(
    context,
    '/cuenta-por-cobrar-detalle',
    arguments: cuenta.id,
  );

  @override
  Widget build(BuildContext context) {
    final resumen = _resumen;

    return Scaffold(
      appBar: CustomGradientAppBar(title: 'Cuentas por cobrar'),
      body: RefreshIndicator(
        onRefresh: _cargar,
        color: HomeEstilo.acento(context),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            if (resumen != null)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                sliver: SliverList.list(
                  children: [
                    CuentasResumen(resumen),
                    const SizedBox(height: 12),
                    _buildBusqueda(),
                    const SizedBox(height: 12),
                    _buildFiltros(resumen),
                  ],
                ),
              ),
            _buildCuentas(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBusqueda() => TextField(
    controller: _busqueda,
    textInputAction: TextInputAction.search,
    onChanged: _alEscribir,
    onSubmitted: (_) => _filtrar(() {}),
    decoration: InputDecoration(
      hintText: 'Cliente, NIT o venta',
      prefixIcon: const Icon(Icons.search),
      suffixIcon: _busqueda.text.isEmpty
          ? null
          : IconButton(
              onPressed: () => _filtrar(_busqueda.clear),
              tooltip: 'Borrar',
              icon: const Icon(Icons.close),
            ),
    ),
  );

  Widget _buildFiltros(ResumenCuentas resumen) {
    final fechas = _fechas;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (final filtro in _Filtro.values)
                FiltroChip(
                  nombre: filtro.nombre,
                  cantidad: '${filtro.cuantas(resumen)}',
                  activo: filtro == _filtro,
                  onTap: () => _filtrar(() => _filtro = filtro),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              FiltroChip(
                nombre: fechas == null
                    ? 'Fecha de vencimiento'
                    : '${fechaCuenta(fechas.start)} al '
                          '${fechaCuenta(fechas.end)}',
                activo: fechas != null,
                icono: Icons.expand_more,
                onTap: _elegirFechas,
              ),
              if (fechas != null)
                IconButton(
                  onPressed: () => _filtrar(() => _fechas = null),
                  tooltip: 'Quitar fechas',
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCuentas(BuildContext context) {
    if (_error != null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: CatalogoMensaje(
          icono: Icons.cloud_off_outlined,
          titulo: 'No se pudieron cargar las cuentas',
          detalle: _error,
          accion: 'Reintentar',
          onAccion: () => _filtrar(() {}),
        ),
      );
    }
    final cuentas = _cuentas;
    if (cuentas == null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: CircularProgressIndicator(color: HomeEstilo.acento(context)),
          ),
        ),
      );
    }
    if (cuentas.isEmpty) return _buildVacio();

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      sliver: SliverList.builder(
        itemCount: cuentas.length + (_hayMas ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == cuentas.length) return _buildMas(context);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CuentaCard(cuentas[i], onTap: () => _abrir(cuentas[i])),
          );
        },
      ),
    );
  }

  /// El final de la lista: al llegar se pide la página que sigue.
  Widget _buildMas(BuildContext context) {
    if (_errorMas) {
      return BotonSuave(
        Icons.refresh,
        'No se pudo cargar más. Reintentar',
        onTap: _cargarMas,
      );
    }
    if (!_cargandoMas) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _cargarMas();
      });
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: CircularProgressIndicator(color: HomeEstilo.acento(context)),
      ),
    );
  }

  Widget _buildVacio() {
    final filtrado = _buscado.isNotEmpty || _fechas != null;
    return SliverFillRemaining(
      hasScrollBody: false,
      child: CatalogoMensaje(
        icono: filtrado
            ? Icons.search_off
            : Icons.account_balance_wallet_outlined,
        titulo: filtrado ? 'Sin resultados' : 'No hay cuentas aquí',
        detalle: filtrado
            ? 'Ninguna cuenta cumple lo que buscas'
            : _filtro == _Filtro.porCobrar
            ? 'Ningún cliente debe nada'
            : null,
        accion: filtrado
            ? 'Quitar filtros'
            : _filtro == _Filtro.todas
            ? 'Actualizar'
            : 'Ver todas',
        onAccion: () => _filtrar(() {
          _busqueda.clear();
          _fechas = null;
          _filtro = filtrado ? _Filtro.porCobrar : _Filtro.todas;
        }),
      ),
    );
  }
}
