import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/prestamos_provider.dart';
import '../../utils/date_picker_utils.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/entrega_piezas.dart';
import '../pedidos/widgets/pedido_piezas.dart';
import '../pedidos/widgets/resumen_piezas.dart';
import '../products/widgets/rangos_precio.dart';
import 'widgets/prestamo_campos.dart';
import 'widgets/prestamo_piezas.dart';
import 'widgets/prestamo_vista.dart';

/// Lo que vuelve ahora de un artículo.
class _Vuelve {
  final campoBuenas = TextEditingController(text: '0');
  final campoDanadas = TextEditingController(text: '0');
  int buenas = 0;
  int danadas = 0;

  int get total => buenas + danadas;

  void poner(int nuevasBuenas, int nuevasDanadas) {
    buenas = nuevasBuenas;
    danadas = nuevasDanadas;
    campoBuenas.text = '$buenas';
    campoDanadas.text = '$danadas';
  }

  void dispose() {
    campoBuenas.dispose();
    campoDanadas.dispose();
  }
}

/// Registra lo que volvió de un préstamo. Devuelve true si se guardó.
class RegistrarDevolucionScreen extends StatefulWidget {
  final dynamic prestamo;

  /// 'cliente', 'evento' o 'proveedor'.
  final String tipo;

  const RegistrarDevolucionScreen({
    super.key,
    required this.prestamo,
    required this.tipo,
  });

  @override
  State<RegistrarDevolucionScreen> createState() =>
      _RegistrarDevolucionScreenState();
}

class _RegistrarDevolucionScreenState extends State<RegistrarDevolucionScreen> {
  late final _prestamo = PrestamoVista(widget.prestamo, widget.tipo);
  late final _pendientes = _prestamo.articulos
      .where((a) => a.faltan > 0)
      .toList();
  late final _vuelve = {for (final a in _pendientes) a.id: _Vuelve()};
  final _observaciones = TextEditingController();
  DateTime _fecha = DateTime.now();
  bool _guardando = false;

  @override
  void dispose() {
    _observaciones.dispose();
    for (final vuelve in _vuelve.values) {
      vuelve.dispose();
    }
    super.dispose();
  }

  /// Los embases que van dentro de una canastilla.
  PrestamoArticulo? _embaseDe(PrestamoArticulo canastilla) {
    final embases = _pendientes.where((a) => a.esEmbase).toList();
    final suyo = canastilla.prestable?.embaseAsociadoId;
    return embases.where((e) => e.prestableId == suyo).firstOrNull ??
        (embases.length == 1 ? embases.first : null);
  }

  /// Con las canastillas vuelven sus embases. Después se pueden corregir.
  void _arrastrarEmbases(PrestamoArticulo articulo) {
    if (!articulo.esCanastilla) return;
    final embase = _embaseDe(articulo);
    if (embase == null) return;

    var buenas = 0;
    var danadas = 0;
    for (final otra in _pendientes) {
      if (!otra.esCanastilla || _embaseDe(otra) != embase) continue;
      final capacidad = otra.prestable?.capacidad ?? 1;
      buenas += _vuelve[otra.id]!.buenas * capacidad;
      danadas += _vuelve[otra.id]!.danadas * capacidad;
    }
    danadas = danadas.clamp(0, embase.faltan);
    buenas = buenas.clamp(0, embase.faltan - danadas);
    _vuelve[embase.id]!.poner(buenas, danadas);
  }

  void _cambiarBuenas(PrestamoArticulo articulo, int cantidad) => setState(() {
    _vuelve[articulo.id]!.buenas = cantidad;
    _arrastrarEmbases(articulo);
  });

  /// Lo dañado se descuenta de lo que se había puesto en buen estado.
  void _cambiarDanadas(PrestamoArticulo articulo, int cantidad) => setState(() {
    final vuelve = _vuelve[articulo.id]!;
    final buenas = vuelve.total - cantidad;
    vuelve.danadas = cantidad;
    vuelve.buenas = buenas < 0 ? 0 : buenas;
    vuelve.campoBuenas.text = '${vuelve.buenas}';
    _arrastrarEmbases(articulo);
  });

  void _volvioTodo() => setState(() {
    for (final articulo in _pendientes) {
      _vuelve[articulo.id]!.poner(articulo.faltan, 0);
    }
  });

  Future<void> _elegirFecha() async {
    final elegida = await DatePickerUtils.showThemedDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (elegida != null && mounted) setState(() => _fecha = elegida);
  }

  Future<void> _guardar() async {
    FocusScope.of(context).unfocus();
    final vuelven = _pendientes.where((a) => _vuelve[a.id]!.total > 0).toList();
    if (vuelven.isEmpty) {
      avisarPrestamo(context, 'Escribe cuánto está volviendo', error: true);
      return;
    }
    for (final articulo in vuelven) {
      if (_vuelve[articulo.id]!.total > articulo.faltan) {
        avisarPrestamo(
          context,
          'De ${articulo.nombre} solo faltan ${articulo.faltan}',
          error: true,
        );
        return;
      }
    }

    final tipo = widget.tipo;
    // A qué almacén vuelve cada unidad lo reparte el servidor, según lo que
    // falta en cada uno
    final datos = {
      'prestamo_${tipo}_id': _prestamo.id,
      'fecha_devolucion': diaServidor(_fecha),
      'observaciones': _observaciones.text.trim(),
      'devolucion_automatica': true,
      'detalles': [
        for (final articulo in vuelven)
          {
            'prestamo_${tipo}_detalle_id': articulo.id,
            'cantidad_devuelta': _vuelve[articulo.id]!.buenas,
            'cantidad_dañada_parcial': 0,
            'cantidad_dañada_total': _vuelve[articulo.id]!.danadas,
          },
      ],
    };

    setState(() => _guardando = true);
    final prestamos = context.read<PrestamosProvider>();
    final guardada = await switch (tipo) {
      'evento' => prestamos.registrarDevolucionEvento(_prestamo.id, datos),
      'proveedor' => prestamos.registrarDevolucionProveedor(
        _prestamo.id,
        datos,
      ),
      _ => prestamos.registrarDevolucionCliente(_prestamo.id, datos),
    };
    if (!mounted) return;
    setState(() => _guardando = false);
    avisarPrestamo(
      context,
      guardada
          ? 'Devolución registrada'
          : prestamos.error ?? 'No se pudo registrar la devolución',
      error: !guardada,
    );
    if (guardada) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CustomGradientAppBar(title: 'Registrar devolución'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrestamoPersona(
              nombre: _prestamo.nombre,
              detalle: '${_prestamo.titulo} #${_prestamo.id}',
              foto: PrestamoFoto.de(_prestamo),
            ),
            const ResumenTitulo('¿Qué está volviendo?'),
            if (_pendientes.isEmpty)
              const PedidoTexto('Ya volvió todo lo de este préstamo')
            else ...[
              BotonSuave(
                Icons.done_all,
                'Volvió todo en buen estado',
                onTap: _guardando ? null : _volvioTodo,
              ),
              for (final articulo in _pendientes)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _buildArticulo(articulo),
                ),
              const ResumenTitulo('Datos'),
              CampoElegir(
                nombre: 'Fecha de devolución',
                valor: fechaCorta(_fecha),
                icono: Icons.calendar_today_outlined,
                onTap: _guardando ? null : _elegirFecha,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _observaciones,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Observaciones (opcional)',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: _pendientes.isEmpty
          ? null
          : BarraAccion(
              texto: 'Registrar devolución',
              ocupado: _guardando,
              onTap: _guardar,
            ),
    );
  }

  Widget _buildArticulo(PrestamoArticulo articulo) {
    final a = articulo;
    final vuelve = _vuelve[a.id]!;
    final quedan = a.faltan - vuelve.total;
    final suave = HomeEstilo.textoSuave(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  a.nombre,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Faltan ${a.faltan}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: HomeEstilo.acento(context),
                ),
              ),
            ],
          ),
          Text(
            [
              a.tipo,
              'prestado ${a.prestadas}',
              if (a.buenas > 0) 'ya volvieron ${a.buenas}',
              if (a.danadas > 0) 'dañados ${a.danadas}',
            ].join(' · '),
            style: TextStyle(fontSize: 13, color: suave),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: CampoCantidad(
                  campo: vuelve.campoBuenas,
                  nombre: 'Buenos',
                  onCambio: _guardando ? null : (n) => _cambiarBuenas(a, n),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CampoCantidad(
                  campo: vuelve.campoDanadas,
                  nombre: 'Dañados',
                  onCambio: _guardando ? null : (n) => _cambiarDanadas(a, n),
                ),
              ),
            ],
          ),
          if (vuelve.total > 0) ...[
            const SizedBox(height: 8),
            Text(
              quedan < 0
                  ? 'Son ${-quedan} más de los que faltan'
                  : quedan == 0
                  ? 'Con esto ya no falta nada'
                  : 'Quedarían $quedan por devolver',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: quedan < 0
                    ? PedidoAviso.rojo(context)
                    : quedan == 0
                    ? RangoEnCarrito.verde(context)
                    : suave,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
