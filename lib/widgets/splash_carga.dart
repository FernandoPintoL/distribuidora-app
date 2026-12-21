import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/app_colors.dart';
import '../screens/cliente/widgets/home/home_cabecera.dart' show CamionReparto;

/// Pantalla de carga mientras se restaura la sesión al abrir la app.
///
/// Continúa la pantalla nativa (flutter_native_splash, ver pubspec.yaml):
/// mismo azul y el logo en el mismo lugar y tamaño, para que el paso de una a
/// otra no se note. Si se cambia el logo aquí, hay que regenerar la nativa.
class SplashCarga extends StatefulWidget {
  const SplashCarga({super.key});

  /// Igual que la imagen nativa: 480 px a 4x.
  static const double tamanoLogo = 120;

  @override
  State<SplashCarga> createState() => _SplashCargaState();
}

class _SplashCargaState extends State<SplashCarga>
    with TickerProviderStateMixin {
  static const double _anchoPista = 220;
  static const double _anchoCamion = 84;

  /// El nombre y el camión aparecen después: el logo ya estaba en la nativa.
  late final AnimationController _entrada = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  )..forward();

  /// El camión cruza la pista una y otra vez mientras dure la carga.
  late final AnimationController _viaje = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _entrada.dispose();
    _viaje.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: AppColors.primary,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Debajo del logo, que queda exactamente al centro
            final debajoDelLogo =
                constraints.maxHeight / 2 + SplashCarga.tamanoLogo / 2 + 24;

            return Stack(
              children: [
                // La imagen ya trae las esquinas redondeadas y transparentes
                Center(
                  child: Image.asset(
                    'assets/splash/logo.png',
                    width: SplashCarga.tamanoLogo,
                    height: SplashCarga.tamanoLogo,
                  ),
                ),
                Positioned(
                  left: 24,
                  right: 24,
                  top: debajoDelLogo,
                  child: FadeTransition(
                    opacity: CurvedAnimation(
                      parent: _entrada,
                      curve: Curves.easeOut,
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'Distribuidora Paucara',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 32),
                        _buildPista(),
                        const SizedBox(height: 14),
                        const Text(
                          'Preparando todo…',
                          style: TextStyle(color: Colors.white70, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Camión que entra por la izquierda y sale por la derecha, sobre una línea.
  Widget _buildPista() {
    const altoCamion = _anchoCamion * 64 / 132;

    return SizedBox(
      width: _anchoPista,
      height: altoCamion + 4,
      child: ShaderMask(
        // Los extremos se desvanecen: el camión aparece y desaparece suave
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => const LinearGradient(
          colors: [
            Colors.transparent,
            Colors.white,
            Colors.white,
            Colors.transparent,
          ],
          stops: [0, 0.2, 0.8, 1],
        ).createShader(rect),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(height: 2, color: Colors.white24),
            ),
            AnimatedBuilder(
              animation: _viaje,
              builder: (context, child) => Positioned(
                left:
                    -_anchoCamion + (_anchoPista + _anchoCamion) * _viaje.value,
                bottom: 2,
                child: child!,
              ),
              child: const CamionReparto(intensidad: 3, ancho: _anchoCamion),
            ),
          ],
        ),
      ),
    );
  }
}
