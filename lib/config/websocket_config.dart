import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter/foundation.dart';

class WebSocketConfig {
  // URL del WebSocket desde variables de entorno
  static String get currentUrl {
    // Intenta obtener NODE_WEBSOCKET_URL primero, si no está disponible usa WEBSOCKET_URL
    final envUrl = dotenv.env['NODE_WEBSOCKET_URL'] ??
                   dotenv.env['WEBSOCKET_URL'];

    // En release mode, si la URL no está disponible, usar la URL de producción
    if (envUrl != null && envUrl.isNotEmpty) {
      return envUrl;
    }

    // Fallback según modo
    if (kReleaseMode) {
      // En release, usar URL segura de producción
      return 'https://socketpaucara.up.railway.app';
    } else {
      // En debug/development, usar localhost
      return 'http://localhost:3000';
    }
  }

  // Timeouts
  static const Duration connectionTimeout = Duration(seconds: 10);
  static const Duration reconnectionDelay = Duration(seconds: 1);
  static const int maxReconnectionAttempts = 30;

  // Eventos
  static const String eventAuthenticate = 'authenticate';
  static const String eventAuthenticated = 'authenticated';
  static const String eventAuthenticationError = 'authentication_error';

  // Eventos de proformas
  // ✅ Sincronizados con Node.js WebSocket Server
  static const String eventProformaCreated = 'proforma.creada';
  static const String eventProformaApproved = 'proforma.aprobada';
  static const String eventProformaRejected = 'proforma.rechazada';
  static const String eventProformaUpdated = 'proforma.actualizada'; // ✅ NUEVO
  static const String eventProformaConverted = 'proforma.convertida';
  static const String eventProformaCoordinationUpdated = 'proforma.coordinacion.actualizada'; // NUEVO

  // Eventos de entregas
  // ✅ Sincronizados con Node.js WebSocket Server
  static const String eventEntregaCreada = 'entrega.creada'; // ✅ NUEVO: Cuando se crea una entrega consolidada
  // El servidor emite 'venta.asignada-entrega' (con guion). Lo que llega desde Laravel como
  // 'venta.asignada.entrega' es el nombre interno de la ruta, no el que reciben los clientes.
  static const String eventVentaAsignadaEntrega = 'venta.asignada-entrega'; // Cuando venta es asignada a entrega
  static const String eventReporteCargoGenerado = 'reporte.cargo_generado'; // ✅ NUEVO: Cuando se genera reporte de carga

  // Eventos de Ventas (Tracking de estado logístico)
  // ✅ Cliente recibe notificación de cambios en su venta
  static const String eventVentaEstadoCambio = 'venta.estado-cambio';
  static const String eventVentaEnTransito = 'venta.en_transito'; // Socket emite con guion bajo
  static const String eventVentaEntregada = 'venta.entregada';
  static const String eventVentaProblema = 'venta.problema';
  static const String eventVentaActualizada = 'venta.actualizada'; // Venta creada o pago cambiado: solo para recargar
  static const String eventVentaPreparacionCarga = 'venta.preparacion-carga'; // Cambio: venta:preparacion-carga → venta.preparacion-carga
  static const String eventVentaListoParaEntrega = 'venta.listo-para-entrega'; // Cambio: venta:listo-para-entrega → venta.listo-para-entrega

  // Eventos de Stock
  static const String eventStockReserved = 'stock_reserved';
  static const String eventStockExpiring = 'stock_reservation_expiring';
  static const String eventStockUpdated = 'product_stock_updated';

  // Eventos de Pagos
  static const String eventPaymentConfirmed = 'payment_confirmed';

  // Eventos de Envíos/Logística
  static const String eventEnvioProgramado = 'envio_programado';
  static const String eventEnvioEnPreparacion = 'envio_en_preparacion';
  static const String eventEnvioEnRuta = 'envio_en_ruta';
  static const String eventUbicacionActualizada = 'ubicacion_actualizada';
  static const String eventEnvioProximo = 'envio_proximo';
  static const String eventEnvioEntregado = 'envio_entregado';
  static const String eventEntregaRechazada = 'entrega_rechazada';

  // Eventos de Entregas/Cargas (flujo de preparación y carga)
  // ✅ Sincronizados con Laravel Broadcast EntregaWebSocketService
  static const String eventEntregaAsignada = 'entrega.asignada'; // ✅ Cambio: entrega:asignada → entrega.asignada
  static const String eventEntregaEstadoCambio = 'entrega.estado-cambio'; // ✅ NUEVO: Cuando entrega cambia de estado
  static const String eventEntregaProgramada = 'entrega.programada';
  static const String eventEntregaEnPreparacionCarga = 'entrega.preparacion_carga';
  static const String eventEntregaEnCarga = 'entrega.en_carga';
  static const String eventEntregaListoParaEntrega = 'entrega.listo_para_entrega';
  static const String eventEntregaEnTransito = 'entrega.en_transito';
  static const String eventEntregaLlegada = 'entrega.llegada';
  static const String eventEntregaCompletada = 'entrega.completada';
  static const String eventEntregaNovedad = 'entrega.novedad';
  static const String eventEntregaCancelada = 'entrega.cancelada';
  static const String eventEntregaSalidoAEntrega = 'entrega.salido-a-entrega'; // ✅ Cliente: Tu pedido salió a entrega
  static const String eventEntregaSalidoPreventistaEntrega = 'entrega.salido-a-entrega-preventista'; // ✅ Preventista: tu venta salió

  // Eventos de Confirmación de Entregas/Cargas (venta confirmada como entregada)
  static const String eventVentaCargada = 'venta.cargada';
  static const String eventCargoProgreso = 'cargo.progreso'; // { confirmadas, total, porcentaje }
  static const String eventCargoConfirmado = 'cargo.confirmado';
  static const String eventVentaConfirmadaEntrega = 'venta.confirmada.entrega'; // Admin/Manager venta entregada
  static const String eventClienteVentaConfirmada = 'cliente.venta.confirmada'; // ✅ Cliente: su venta fue entregada
  static const String eventPreventistaVentaConfirmada = 'preventista.venta.confirmada'; // ✅ Preventista: su venta fue entregada

  // Eventos de Rutas (nuevos para planificación de entregas)
  // ✅ Sincronizados con Laravel Broadcast (RutaPlanificada, RutaModificada, RutaDetalleActualizado)
  static const String eventRutaPlanificada = 'ruta.planificada';
  static const String eventRutaModificada = 'ruta.modificada';
  static const String eventRutaDetalleActualizado = 'ruta.detalle.actualizado';

  // Eventos de Créditos (NUEVA FASE 3)
  // ✅ Sincronizados con Laravel CreditoWebSocketService
  static const String eventCreditoVencido = 'notify/credito-vencido';
  static const String eventCreditoCritico = 'notify/credito-critico';
  static const String eventCreditoPagoRegistrado = 'notify/credito-pago-registrado';

  // Eventos de Notificaciones Recurrentes (FASE 3)
  // ✅ Sincronizados con Laravel Broadcasting + Socket.IO
  static const String eventNotificacionRecurrente = 'notificacion-recurrente-emitida';

  // Eventos de Préstamos
  // ✅ Sincronizados con Laravel PrestamoWebSocketService
  static const String eventPrestamoClienteCreado = 'prestamo.cliente.creado';
  static const String eventPrestamoClienteAnulado = 'prestamo.cliente.anulado';
  static const String eventPrestamoEventoCreado = 'prestamo.evento.creado';
  static const String eventPrestamoEventoAnulado = 'prestamo.evento.anulado';
  static const String eventPrestamoProveedorCreado = 'prestamo.proveedor.creado';
  static const String eventPrestamoProveedorAnulado = 'prestamo.proveedor.anulado';

  // Eventos de Devoluciones de Préstamos
  static const String eventDevolucionClienteRegistrada = 'devolucion.cliente.registrada';
  static const String eventDevolucionClienteAnulada = 'devolucion.cliente.anulada';
  static const String eventDevolucionEventoRegistrada = 'devolucion.evento.registrada';
  static const String eventDevolucionEventoAnulada = 'devolucion.evento.anulada';
  static const String eventDevolucionProveedorRegistrada = 'devolucion.proveedor.registrada';
  static const String eventDevolucionProveedorAnulada = 'devolucion.proveedor.anulada';

  // Eventos del Sistema
  static const String eventConnect = 'connect';
  static const String eventDisconnect = 'disconnect';
  static const String eventError = 'error';
  static const String eventServerShutdown = 'server_shutdown';
}
