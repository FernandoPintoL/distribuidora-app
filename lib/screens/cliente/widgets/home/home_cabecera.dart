import 'package:flutter/material.dart';
import '../../../../config/app_colors.dart';
import '../../../../models/proforma_stats.dart';
import '../../../../widgets/widgets.dart';
import 'home_estilo.dart';

/// Barra superior fija del inicio: logo, buscador, notificaciones y, si hace
/// falta, carrito.
class HomeBarraSuperior extends StatelessWidget {
  static const double _altoBuscador = 60;

  /// Alto total sin contar la barra de estado.
  static const double alto = kToolbarHeight + _altoBuscador;

  final VoidCallback onBuscar;
  final String textoBuscar;
  final bool conCarrito;

  const HomeBarraSuperior({
    super.key,
    required this.onBuscar,
    this.textoBuscar = 'Buscar productos...',
    this.conCarrito = true,
  });

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      automaticallyImplyLeading: false,
      backgroundColor: Theme.of(context).primaryColor,
      foregroundColor: Colors.white,
      titleSpacing: 12,
      title: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Image.asset(
              'assets/icons/icon.png',
              width: 36,
              height: 36,
              cacheWidth: 144,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Distribuidora Paucara',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      actions: [
        const NotificationBadgeAction(),
        if (conCarrito) const CartBadgeAction(),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(_altoBuscador),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
          child: _Buscador(texto: textoBuscar, onTap: onBuscar),
        ),
      ),
    );
  }
}

/// No escribe aquí: lleva al buscador de verdad.
class _Buscador extends StatelessWidget {
  final String texto;
  final VoidCallback onTap;

  const _Buscador({required this.texto, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final gris = HomeEstilo.textoSuave(context);
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 48,
          child: Row(
            children: [
              const SizedBox(width: 14),
              Icon(Icons.search, color: gris, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  texto,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: gris, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Saludo y resumen de pedidos, sobre el azul de marca.
class HomeCabecera extends StatelessWidget {
  final String nombre;
  final String subtitulo;
  final ProformaStats? stats;
  final bool cargandoStats;
  final VoidCallback onVerPedidos;

  /// Números a mostrar, con su etiqueta. null = los pedidos de [stats].
  final List<(int?, String)>? datos;

  /// Franja dorada debajo de los números. null = la de [stats], si tiene.
  final String? aviso;

  const HomeCabecera({
    super.key,
    required this.nombre,
    this.subtitulo = '¿Qué necesitas pedir hoy?',
    this.datos,
    this.aviso,
    required this.stats,
    required this.cargandoStats,
    required this.onVerPedidos,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Theme.of(context).primaryColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Las ruedas quedan apoyadas sobre la tarjeta. Compensa el
                    // margen de 16 para entrar y salir por el borde de la pantalla
                    const Positioned(
                      left: -16,
                      right: -16,
                      bottom: 0,
                      child: _CamionEnMarcha(),
                    ),
                    Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(minHeight: 72),
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '¡Hola, $nombre!',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitulo,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                _ResumenPedidos(
                  stats: stats,
                  datos: datos,
                  aviso: aviso,
                  cargando: cargandoStats,
                  onTap: onVerPedidos,
                ),
              ],
            ),
          ),
          // El contenido entra sobre el azul con las esquinas redondeadas
          Container(
            height: 20,
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              // Tapa la línea azul que deja el redondeo de píxeles
              boxShadow: [
                BoxShadow(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ResumenPedidos extends StatelessWidget {
  final ProformaStats? stats;
  final List<(int?, String)>? datos;
  final String? aviso;
  final bool cargando;
  final VoidCallback onTap;

  const _ResumenPedidos({
    required this.stats,
    required this.datos,
    required this.aviso,
    required this.cargando,
    required this.onTap,
  });

  String? get _alerta {
    final alertas = stats?.alertas;
    if (alertas == null || !alertas.tieneAlertas) return null;
    if (alertas.vencidas > 0) {
      return alertas.vencidas == 1
          ? '1 pedido vencido'
          : '${alertas.vencidas} pedidos vencidos';
    }
    return alertas.porVencer == 1
        ? '1 pedido por vencer'
        : '${alertas.porVencer} pedidos por vencer';
  }

  /// Sin dato no se inventa un cero.
  String _valor(int? n) => n != null ? '$n' : (cargando ? '…' : '–');

  @override
  Widget build(BuildContext context) {
    final alerta = aviso ?? _alerta;
    final numeros = [
      if (datos case final datos?)
        for (final (valor, etiqueta) in datos) (_valor(valor), etiqueta)
      else ...[
        (_valor(stats?.porEstado.pendiente), 'Pendientes'),
        (_valor(stats?.porEstado.convertida), 'Aprobados'),
      ],
    ];
    return Material(
      color: AppColors.primaryLight,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
              child: Row(
                children: [
                  const Icon(
                    Icons.local_shipping_outlined,
                    color: AppColors.secondaryLight,
                    size: 34,
                  ),
                  const SizedBox(width: 8),
                  for (final (valor, etiqueta) in numeros) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: _Dato(valor: valor, etiqueta: etiqueta),
                    ),
                  ],
                  const Icon(Icons.chevron_right, color: Colors.white70),
                ],
              ),
            ),
            if (alerta != null)
              Container(
                color: AppColors.secondaryLight,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.schedule,
                      size: 18,
                      color: AppColors.primaryDark,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        alerta,
                        style: const TextStyle(
                          color: AppColors.primaryDark,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  final String valor;
  final String etiqueta;

  const _Dato({required this.valor, required this.etiqueta});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          valor,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w700,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            etiqueta,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

/// El camión entra por la izquierda, se detiene junto al saludo, sigue viaje
/// por la derecha y vuelve a empezar.
class _CamionEnMarcha extends StatefulWidget {
  const _CamionEnMarcha();

  @override
  State<_CamionEnMarcha> createState() => _CamionEnMarchaState();
}

class _CamionEnMarchaState extends State<_CamionEnMarcha>
    with SingleTickerProviderStateMixin {
  late final AnimationController _viaje = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  )..repeat();

  /// 0 = fuera por la izquierda, 1 = detenido, 2 = fuera por la derecha.
  late final Animation<double> _tramo = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 0.0,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 30,
    ),
    TweenSequenceItem(tween: ConstantTween(1), weight: 50),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 2.0,
      ).chain(CurveTween(curve: Curves.easeInCubic)),
      weight: 20,
    ),
  ]).animate(_viaje);

  @override
  void dispose() {
    _viaje.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Con las animaciones desactivadas en el teléfono, queda detenido
    final quieto = MediaQuery.disableAnimationsOf(context);

    return ClipRect(
      // Al moverse no se vuelve a dibujar el resto de la cabecera
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final ancho = constraints.maxWidth;
            final anchoCamion = _CamionPainter._medida.width;
            final parada = ancho - anchoCamion - 20;

            return AnimatedBuilder(
              animation: quieto ? kAlwaysCompleteAnimation : _tramo,
              builder: (context, child) {
                final tramo = quieto ? 1.0 : _tramo.value;
                final x = tramo <= 1
                    ? -anchoCamion + (parada + anchoCamion) * tramo
                    : parada + (ancho - parada) * (tramo - 1);
                return Transform.translate(offset: Offset(x, 0), child: child);
              },
              child: const Align(
                alignment: Alignment.bottomLeft,
                heightFactor: 1,
                child: RepaintBoundary(child: CamionReparto()),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Camión de reparto junto al saludo, con las ruedas sobre el borde de abajo.
/// Dibujado: no gasta datos ni peso. Se usa también en el login.
class CamionReparto extends StatelessWidget {
  /// Multiplica la opacidad del dibujo: 1 = tenue, de fondo.
  final double intensidad;

  /// null = tamaño natural (132 x 64).
  final double? ancho;

  const CamionReparto({super.key, this.intensidad = 1, this.ancho});

  @override
  Widget build(BuildContext context) {
    const medida = _CamionPainter._medida;
    return CustomPaint(
      size: ancho == null
          ? medida
          : Size(ancho!, ancho! * medida.height / medida.width),
      painter: _CamionPainter(intensidad),
    );
  }
}

class _CamionPainter extends CustomPainter {
  final double intensidad;

  const _CamionPainter([this.intensidad = 1]);

  static const _medida = Size(132, 64);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _medida.width, size.height / _medida.height);

    Path caja(double x, double y, double ancho, double alto, double radio) =>
        Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, ancho, alto),
            Radius.circular(radio),
          ),
        );
    Path circulo(double x, double radio) =>
        Path()..addOval(Rect.fromCircle(center: Offset(x, 54), radius: radio));
    Path sin(Path forma, List<Path> huecos) => huecos.fold(
      forma,
      (resto, hueco) => Path.combine(PathOperation.difference, resto, hueco),
    );

    final cabina = Path()
      ..moveTo(94, 20)
      ..lineTo(112, 20)
      ..quadraticBezierTo(115, 20, 117, 23)
      ..lineTo(126, 35)
      ..quadraticBezierTo(128, 37, 128, 40)
      ..lineTo(128, 51)
      ..quadraticBezierTo(128, 54, 125, 54)
      ..lineTo(94, 54)
      ..close();
    final ventana = Path()
      ..moveTo(99, 25)
      ..lineTo(111, 25)
      ..lineTo(119, 36)
      ..lineTo(99, 36)
      ..close();
    final ruedas = [circulo(48, 13), circulo(110, 13)];

    void pintar(Path forma, double opacidad) => canvas.drawPath(
      forma,
      Paint()
        ..color = Colors.white.withValues(
          alpha: (opacidad * intensidad).clamp(0.0, 1.0),
        ),
    );

    pintar(sin(caja(26, 4, 65, 50, 4), ruedas), 0.14);
    pintar(sin(cabina, [ventana, ...ruedas]), 0.20);
    for (final x in const [48.0, 110.0]) {
      pintar(sin(circulo(x, 10), [circulo(x, 4)]), 0.26);
    }
    // Líneas de velocidad
    for (final (x, y, ancho) in const [
      (8.0, 16.0, 13.0),
      (0.0, 27.0, 21.0),
      (10.0, 38.0, 11.0),
    ]) {
      pintar(caja(x, y, ancho, 2.5, 1.2), 0.14);
    }
  }

  @override
  bool shouldRepaint(_CamionPainter oldDelegate) =>
      oldDelegate.intensidad != intensidad;
}
