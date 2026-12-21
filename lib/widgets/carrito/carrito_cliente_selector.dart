import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import '../../models/client.dart';
import '../../providers/providers.dart';
import '../../screens/cliente/widgets/home/home_estilo.dart';
import '../../screens/clients/client_detail_screen.dart';
import '../../screens/clients/client_form_screen.dart';

/// Para quién es el pedido. Solo lo usa el preventista.
class CarritoClienteSelector extends StatefulWidget {
  final CarritoProvider carritoProvider;
  final ClientProvider clientProvider;

  const CarritoClienteSelector({
    super.key,
    required this.carritoProvider,
    required this.clientProvider,
  });

  @override
  State<CarritoClienteSelector> createState() => _CarritoClienteSelectorState();
}

class _CarritoClienteSelectorState extends State<CarritoClienteSelector> {
  final _controller = TextEditingController();

  /// Se pidió elegir otro cliente aunque ya haya uno.
  bool _cambiando = false;

  /// Texto de la última búsqueda; null = todavía no se buscó.
  String? _buscado;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Sin texto trae los primeros 20 clientes.
  void _buscar() {
    FocusScope.of(context).unfocus();
    final texto = _controller.text.trim();
    setState(() => _buscado = texto);
    widget.clientProvider.loadClients(search: texto, active: true, perPage: 20);
  }

  void _cerrarBusqueda() {
    _controller.clear();
    setState(() {
      _cambiando = false;
      _buscado = null;
    });
  }

  Future<void> _crear() async {
    final creado = await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const ClientFormScreen()));
    if (creado != true || !mounted) return;
    _controller.clear();
    _buscar();
  }

  void _verDetalle(Client cliente) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ClientDetailScreen(client: cliente)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cliente = widget.carritoProvider.clienteSeleccionado;
    final editando = widget.carritoProvider.editandoProforma;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: HomeEstilo.tarjeta(context),
      // Los ListTile pintan su efecto sobre el Material más cercano
      child: Material(
        type: MaterialType.transparency,
        child: editando || (cliente != null && !_cambiando)
            ? _buildElegido(cliente, editando)
            : _buildBusqueda(cliente),
      ),
    );
  }

  Widget _buildElegido(Client? cliente, bool editando) {
    final suave = HomeEstilo.textoSuave(context);
    final acento = HomeEstilo.acento(context);
    return Row(
      children: [
        Icon(Icons.storefront_outlined, color: acento),
        const SizedBox(width: 12),
        Expanded(
          child: InkWell(
            onTap: cliente == null ? null : () => _verDetalle(cliente),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pedido para',
                  style: TextStyle(fontSize: 12, color: suave),
                ),
                Text(
                  cliente?.nombre ?? 'Cliente no especificado',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (cliente != null)
          IconButton(
            onPressed: () => _verDetalle(cliente),
            tooltip: 'Ver detalle del cliente',
            color: suave,
            icon: const Icon(Icons.info_outline, size: 20),
          ),
        if (editando)
          Tooltip(
            message: 'Al editar una proforma no se puede cambiar el cliente',
            triggerMode: TooltipTriggerMode.tap,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(Icons.lock_outline, size: 20, color: suave),
            ),
          )
        else
          TextButton(
            onPressed: () => setState(() => _cambiando = true),
            style: TextButton.styleFrom(foregroundColor: acento),
            child: const Text('Cambiar'),
          ),
      ],
    );
  }

  Widget _buildBusqueda(Client? cliente) {
    final acento = HomeEstilo.acento(context);
    final cargando = widget.clientProvider.isLoading;
    final estilo = TextButton.styleFrom(foregroundColor: acento);
    OutlineInputBorder borde(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: color),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '¿Para quién es el pedido?',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _controller,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _buscar(),
          decoration: InputDecoration(
            hintText: 'Buscar cliente',
            hintStyle: TextStyle(
              fontSize: 15,
              color: HomeEstilo.textoSuave(context),
            ),
            isDense: true,
            filled: true,
            fillColor: HomeEstilo.fondoSuave(context),
            border: borde(Colors.transparent),
            enabledBorder: borde(Colors.transparent),
            focusedBorder: borde(acento),
            suffixIcon: cargando
                ? Padding(
                    padding: const EdgeInsets.all(14),
                    child: SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: acento,
                      ),
                    ),
                  )
                : IconButton(
                    onPressed: _buscar,
                    tooltip: 'Buscar',
                    color: acento,
                    icon: const Icon(Icons.search),
                  ),
          ),
        ),
        if (_buscado != null && !cargando) ..._buildResultados(),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            TextButton.icon(
              onPressed: _crear,
              style: estilo,
              icon: const Icon(Icons.person_add_alt, size: 18),
              label: const Text('Crear cliente'),
            ),
            if (cliente != null)
              TextButton(
                onPressed: _cerrarBusqueda,
                style: estilo,
                child: const Text('Cancelar'),
              ),
          ],
        ),
      ],
    );
  }

  List<Widget> _buildResultados() {
    final clientes = widget.clientProvider.clients;
    final suave = HomeEstilo.textoSuave(context);
    if (clientes.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            _buscado!.isEmpty
                ? 'No hay clientes para mostrar'
                : 'No encontramos clientes con "$_buscado"',
            style: TextStyle(fontSize: 14, color: suave),
          ),
        ),
      ];
    }
    return [
      const SizedBox(height: 8),
      for (final (i, cliente) in clientes.indexed) ...[
        if (i > 0) Divider(height: 1, color: HomeEstilo.borde(context)),
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          onTap: () {
            widget.carritoProvider.setClienteSeleccionado(cliente);
            _cerrarBusqueda();
          },
          title: Text(
            cliente.nombre,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          subtitle: Text.rich(
            TextSpan(
              style: TextStyle(fontSize: 13, color: suave),
              children: [
                if (cliente.telefono?.isNotEmpty ?? false)
                  TextSpan(text: '${cliente.telefono} · '),
                cliente.puedeTenerCredito
                    ? const TextSpan(
                        text: 'Con crédito',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.success,
                        ),
                      )
                    : const TextSpan(text: 'Sin crédito'),
              ],
            ),
          ),
          trailing: IconButton(
            onPressed: () => _verDetalle(cliente),
            tooltip: 'Ver detalle del cliente',
            color: suave,
            icon: const Icon(Icons.info_outline, size: 20),
          ),
        ),
      ],
    ];
  }
}
