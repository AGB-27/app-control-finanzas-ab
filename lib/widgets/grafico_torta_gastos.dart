import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/movimiento.dart';
import '../utils/formatters.dart';

class _PorcionGrafico {
  final String etiqueta;
  final double monto;
  final Color color;
  final bool esSobrante;

  const _PorcionGrafico({
    required this.etiqueta,
    required this.monto,
    required this.color,
    this.esSobrante = false,
  });
}

class GraficoTortaGastos extends StatelessWidget {
  final List<Movimiento> movimientosDelMes;
  final double totalIngresos;
  final double totalGastos;

  const GraficoTortaGastos({
    super.key,
    required this.movimientosDelMes,
    required this.totalIngresos,
    required this.totalGastos,
  });

  static const List<Color> _paletaCategorias = [
    Color(0xFFEF5350), // Rojo
    Color(0xFFFFA726), // Naranja
    Color(0xFFAB47BC), // Violeta
    Color(0xFF42A5F5), // Azul
    Color(0xFFEC407A), // Rosa
    Color(0xFFFFEE58), // Amarillo
    Color(0xFF26C6DA), // Cian
    Color(0xFF8D6E63), // Marrón
  ];

  static const Map<MedioPago, Color> _coloresMedioPago = {
    MedioPago.transferencia: Color(0xFF42A5F5), // Azul
    MedioPago.debitoAutomatico: Color(0xFFAB47BC), // Violeta
    MedioPago.qr: Color(0xFF26C6DA), // Cian
    MedioPago.tarjetaDebito: Color(0xFF66BB6A), // Verde
    MedioPago.tarjetaCredito: Color(0xFFEF5350), // Rojo
    MedioPago.efectivo: Color(0xFFFFA726), // Naranja
  };

  List<_PorcionGrafico> _armarPorcionesCategorias() {
    final Map<String, double> gastosPorCategoria = {};
    for (final m in movimientosDelMes) {
      if (m.tipo == TipoMovimiento.gasto) {
        gastosPorCategoria[m.categoria] =
            (gastosPorCategoria[m.categoria] ?? 0.0) + m.montoEnARS;
      }
    }

    final entradasOrdenadas = gastosPorCategoria.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final List<_PorcionGrafico> porciones = [];
    for (int i = 0; i < entradasOrdenadas.length; i++) {
      final entry = entradasOrdenadas[i];
      porciones.add(
        _PorcionGrafico(
          etiqueta: entry.key,
          monto: entry.value,
          color: _paletaCategorias[i % _paletaCategorias.length],
        ),
      );
    }

    // Agregamos Disponible/Liquidez SOLO si es mayor a 0
    final double sobrante = totalIngresos - totalGastos;
    if (sobrante > 0) {
      porciones.add(
        _PorcionGrafico(
          etiqueta: 'Disponible/Liquidez',
          monto: sobrante,
          color: Colors.greenAccent.shade400,
          esSobrante: true,
        ),
      );
    }

    return porciones;
  }

  List<_PorcionGrafico> _armarPorcionesMediosPago() {
    final Map<MedioPago?, double> gastosPorMedio = {};
    for (final m in movimientosDelMes) {
      if (m.tipo == TipoMovimiento.gasto) {
        gastosPorMedio[m.medioPago] =
            (gastosPorMedio[m.medioPago] ?? 0.0) + m.montoEnARS;
      }
    }

    final entradasOrdenadas = gastosPorMedio.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return entradasOrdenadas.map((entry) {
      final medio = entry.key;
      return _PorcionGrafico(
        etiqueta: medio?.etiqueta ?? 'Sin especificar',
        monto: entry.value,
        color: medio != null
            ? (_coloresMedioPago[medio] ?? Colors.blueGrey)
            : Colors.blueGrey,
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final porcionesCat = _armarPorcionesCategorias();
    final totalCat = porcionesCat.fold(0.0, (sum, p) => sum + p.monto);

    final porcionesMedio = _armarPorcionesMediosPago();
    final totalMedio = porcionesMedio.fold(0.0, (sum, p) => sum + p.monto);

    final tieneCat = porcionesCat.isNotEmpty && totalCat > 0;
    final tieneMedio = porcionesMedio.isNotEmpty && totalMedio > 0;

    if (!tieneCat && !tieneMedio) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Card(
        elevation: 0,
        color: colors.surfaceContainerHighest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Distribución del mes',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final mostrarLadoALado =
                      constraints.maxWidth >= 520 && tieneCat && tieneMedio;

                  final seccionCat = tieneCat
                      ? _SeccionGrafico(
                          subtitulo: 'Por categoría',
                          porciones: porcionesCat,
                          totalBase: totalCat,
                          colorFondoCentro: colors.surfaceContainerHighest,
                        )
                      : null;

                  final seccionMedio = tieneMedio
                      ? _SeccionGrafico(
                          subtitulo: 'Por medio de pago',
                          porciones: porcionesMedio,
                          totalBase: totalMedio,
                          colorFondoCentro: colors.surfaceContainerHighest,
                        )
                      : null;

                  if (mostrarLadoALado) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: seccionCat!),
                        Container(
                          width: 1,
                          height: 180,
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          color: colors.outlineVariant.withValues(alpha: 0.4),
                        ),
                        Expanded(child: seccionMedio!),
                      ],
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (seccionCat != null) seccionCat,
                      if (seccionCat != null && seccionMedio != null) ...[
                        const SizedBox(height: 20),
                        const Divider(height: 1),
                        const SizedBox(height: 16),
                      ],
                      if (seccionMedio != null) seccionMedio,
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeccionGrafico extends StatelessWidget {
  final String subtitulo;
  final List<_PorcionGrafico> porciones;
  final double totalBase;
  final Color colorFondoCentro;

  const _SeccionGrafico({
    required this.subtitulo,
    required this.porciones,
    required this.totalBase,
    required this.colorFondoCentro,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          subtitulo,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 120,
              height: 120,
              child: CustomPaint(
                painter: _TortaPainter(
                  porciones: porciones,
                  total: totalBase,
                  colorFondoCentro: colorFondoCentro,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: porciones.map((p) {
                  final porcentaje = (p.monto / totalBase) * 100;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: p.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            p.etiqueta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      fontWeight: p.esSobrante
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                      color: p.esSobrante
                                          ? Colors.greenAccent.shade400
                                          : colors.onSurface,
                                    ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${porcentaje.toStringAsFixed(1)}%',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Divider(height: 1),
        const SizedBox(height: 8),
        ...porciones.map((p) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: p.color,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          p.esSobrante ? 'Disponible/Liquidez' : p.etiqueta,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontWeight: p.esSobrante
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: p.esSobrante
                                        ? Colors.greenAccent.shade400
                                        : colors.onSurface,
                                  ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatearARS(p.monto),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: p.esSobrante
                            ? Colors.greenAccent.shade400
                            : colors.onSurface,
                      ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class _TortaPainter extends CustomPainter {
  final List<_PorcionGrafico> porciones;
  final double total;
  final Color colorFondoCentro;

  _TortaPainter({
    required this.porciones,
    required this.total,
    required this.colorFondoCentro,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    double startAngle = -math.pi / 2;

    final paint = Paint()..style = PaintingStyle.fill;

    for (final p in porciones) {
      final sweepAngle = (p.monto / total) * 2 * math.pi;
      paint.color = p.color;
      canvas.drawArc(rect, startAngle, sweepAngle, true, paint);
      startAngle += sweepAngle;
    }

    if (porciones.length > 1) {
      final separador = Paint()
        ..color = colorFondoCentro
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      double angle = -math.pi / 2;
      for (final p in porciones) {
        final end = Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        );
        canvas.drawLine(center, end, separador);
        angle += (p.monto / total) * 2 * math.pi;
      }
    }

    final paintCentro = Paint()
      ..color = colorFondoCentro
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius * 0.52, paintCentro);
  }

  @override
  bool shouldRepaint(covariant _TortaPainter oldDelegate) {
    return oldDelegate.total != total ||
        oldDelegate.porciones.length != porciones.length ||
        oldDelegate.colorFondoCentro != colorFondoCentro;
  }
}
