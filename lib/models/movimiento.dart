enum TipoMovimiento { ingreso, gasto }

enum Moneda { ars, usd }

enum MedioPago {
  transferencia('Transferencia'),
  debitoAutomatico('Débito Automático'),
  qr('QR'),
  tarjetaDebito('Tarjeta de Débito'),
  tarjetaCredito('Tarjeta de Crédito'),
  efectivo('Efectivo');

  final String etiqueta;
  const MedioPago(this.etiqueta);
}

class Movimiento {
  final String id;
  final TipoMovimiento tipo;
  final Moneda moneda;
  final double monto;
  final double cotizacionUSD;
  final String descripcion;
  final String categoria;
  final MedioPago? medioPago;
  final DateTime fecha;

  Movimiento({
    required this.id,
    required this.tipo,
    this.moneda = Moneda.ars,
    required this.monto,
    this.cotizacionUSD = 1.0,
    required this.descripcion,
    required this.categoria,
    this.medioPago,
    required this.fecha,
  });

  /// Siempre devuelve el valor convertido a pesos argentinos (ARS).
  double get montoEnARS =>
      moneda == Moneda.usd ? monto * cotizacionUSD : monto;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tipo': tipo.name,
      'moneda': moneda.name,
      'monto': monto,
      'cotizacionUSD': cotizacionUSD,
      'descripcion': descripcion,
      'categoria': categoria,
      'medioPago': medioPago?.name,
      'fecha': fecha.toIso8601String(),
    };
  }

  factory Movimiento.fromMap(Map<String, dynamic> map) {
    final medioRaw = map['medioPago'] as String?;
    MedioPago? medio;
    if (medioRaw != null) {
      for (final m in MedioPago.values) {
        if (m.name == medioRaw) {
          medio = m;
          break;
        }
      }
    }

    return Movimiento(
      id: map['id'] as String,
      tipo: TipoMovimiento.values.firstWhere(
        (t) => t.name == map['tipo'],
        orElse: () => TipoMovimiento.gasto,
      ),
      moneda: Moneda.values.firstWhere(
        (m) => m.name == map['moneda'],
        orElse: () => Moneda.ars,
      ),
      monto: (map['monto'] as num).toDouble(),
      cotizacionUSD: (map['cotizacionUSD'] as num?)?.toDouble() ?? 1.0,
      descripcion: map['descripcion'] as String,
      categoria: map['categoria'] as String,
      medioPago: medio,
      fecha: DateTime.parse(map['fecha'] as String),
    );
  }
}
