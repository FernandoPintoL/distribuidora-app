import 'package:distribuidora/services/local_notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? url(String? u) => LocalNotificationService.resolverUrlImagen(
    u,
    baseWeb: 'http://192.168.1.5:8000/',
  );

  test('completa las rutas relativas y respeta las absolutas', () {
    expect(
      url('/storage/notificacion/a.png'),
      'http://192.168.1.5:8000/storage/notificacion/a.png',
    );
    expect(url('https://x.com/a.jpg'), 'https://x.com/a.jpg');
  });

  test('sin imagen propia no devuelve URL', () {
    expect(url(null), isNull);
    expect(url(''), isNull);
    expect(url('https://x.com/storage/notificacion/ic_notification.png'), isNull);
  });
}
