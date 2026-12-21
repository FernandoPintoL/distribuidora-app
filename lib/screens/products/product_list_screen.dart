import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/home_productos.dart';
import 'widgets/catalogo_filtros.dart';
import 'widgets/catalogo_grilla.dart';
import '../../providers/promociones_provider.dart';

/// Catálogo de productos en tarjetas de dos columnas. El personal (preventista,
/// admin...) ve además el SKU, el stock y el subtotal para armar pedidos.
class ProductListScreen extends StatefulWidget {
  /// Dentro de un tab: la barra superior la pone la pantalla que lo contiene.
  final bool enTab;

  /// Buscador controlado desde afuera (el inicio del cliente abre el catálogo
  /// con el buscador listo o una categoría elegida). Los libera quien los crea.
  final TextEditingController? searchController;
  final FocusNode? searchFocusNode;

  const ProductListScreen({
    super.key,
    this.enTab = false,
    this.searchController,
    this.searchFocusNode,
  });

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen>
    with WidgetsBindingObserver {
  late final TextEditingController _searchController =
      widget.searchController ?? TextEditingController();
  final _scrollController = ScrollController();
  late final FocusNode _searchFocusNode = widget.searchFocusNode ?? FocusNode();
  bool _isLoadingMore = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Precios promocionales para marcar los productos en promoción
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<PromocionesProvider>().cargar();
    });
    _scrollController.addListener(_onScroll);

    Future.delayed(Duration.zero, () {
      if (!mounted) return;
      final filtrosProvider = context.read<FiltrosProductoProvider>();
      filtrosProvider.loadFiltros();

      _reloadProducts();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Con la búsqueda que sigue escrita en pantalla
      _loadProducts();
    }
  }

  void _reloadProducts() {
    final productProvider = context.read<ProductProvider>();
    final filtrosProvider = context.read<FiltrosProductoProvider>();
    productProvider.clearProducts();
    productProvider.loadProducts(
      categoryId: filtrosProvider.categoriaIdSeleccionada,
      brandId: filtrosProvider.marcaIdSeleccionada,
    );
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    if (widget.searchController == null) _searchController.dispose();
    if (widget.searchFocusNode == null) _searchFocusNode.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onScroll() {
    final posicion = _scrollController.position;
    if (posicion.pixels >= posicion.maxScrollExtent * 0.9) _cargarMas();
  }

  Future<void> _cargarMas() async {
    final productProvider = context.read<ProductProvider>();
    if (_isLoadingMore ||
        productProvider.isLoading ||
        !productProvider.hasMorePages) {
      return;
    }
    _isLoadingMore = true;
    final filtrosProvider = context.read<FiltrosProductoProvider>();
    try {
      await productProvider.loadMoreProducts(
        search: _searchController.text.isEmpty ? null : _searchController.text,
        categoryId: filtrosProvider.categoriaIdSeleccionada,
        brandId: filtrosProvider.marcaIdSeleccionada,
      );
    } finally {
      _isLoadingMore = false;
    }
  }

  Future<void> _loadProducts() async {
    final productProvider = context.read<ProductProvider>();
    final filtrosProvider = context.read<FiltrosProductoProvider>();
    await productProvider.loadProducts(
      search: _searchController.text.isEmpty ? null : _searchController.text,
      categoryId: filtrosProvider.categoriaIdSeleccionada,
      brandId: filtrosProvider.marcaIdSeleccionada,
    );
  }

  void _performSearch() {
    _searchFocusNode.unfocus();
    _loadProducts();
  }

  void _clearSearch() {
    _searchController.clear();
    _loadProducts();
  }

  /// Quita búsqueda y filtros.
  void _verTodo() {
    _searchController.clear();
    context.read<FiltrosProductoProvider>().limpiarFiltros();
    _loadProducts();
  }

  @override
  Widget build(BuildContext context) {
    final esCliente = (context.read<AuthProvider>().user?.roles ?? const [])
        .any((rol) => rol.toLowerCase() == 'cliente');

    return Scaffold(
      appBar: widget.enTab
          ? null
          : CustomGradientAppBar(
              title: esCliente ? 'Productos' : 'Crear pedido',
              actions: const [CartBadgeAction()],
            ),
      body: Column(
        children: [
          CatalogoBuscador(
            controller: _searchController,
            focusNode: _searchFocusNode,
            onBuscar: _performSearch,
            onLimpiar: _clearSearch,
          ),
          CatalogoFiltros(onCambio: _loadProducts),
          Expanded(
            child: Consumer<ProductProvider>(
              builder: (context, provider, _) =>
                  _buildProductos(provider, esCliente),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const CatalogoBarraCarrito(),
    );
  }

  Widget _buildProductos(ProductProvider provider, bool esCliente) {
    if (provider.isLoading) {
      return const SingleChildScrollView(
        physics: NeverScrollableScrollPhysics(),
        padding: EdgeInsets.only(top: 4),
        child: HomeProductos(productos: null),
      );
    }

    if (provider.products.isEmpty) {
      // Si falla una página siguiente se conserva lo que ya estaba en pantalla
      if (provider.errorMessage != null) {
        return CatalogoMensaje(
          icono: Icons.cloud_off_outlined,
          titulo: 'No se pudieron cargar los productos',
          detalle: provider.errorMessage,
          accion: 'Reintentar',
          onAccion: _loadProducts,
        );
      }
      final filtrado =
          _searchController.text.isNotEmpty ||
          context.read<FiltrosProductoProvider>().hayFiltrosActivos;
      return CatalogoMensaje(
        icono: filtrado ? Icons.search_off : Icons.inventory_2_outlined,
        titulo: filtrado
            ? 'No encontramos productos'
            : 'No hay productos disponibles',
        detalle: filtrado
            ? 'Prueba con otra palabra o quita los filtros'
            : null,
        accion: filtrado ? 'Ver todo el catálogo' : 'Actualizar',
        onAccion: _verTodo,
      );
    }

    return CatalogoGrilla(
      productProvider: provider,
      scrollController: _scrollController,
      onRefresh: _loadProducts,
      onCargarMas: _cargarMas,
      conDatosInternos: !esCliente,
    );
  }
}
