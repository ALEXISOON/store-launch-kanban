import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:login_app/models/tarjeta.dart';
import 'package:login_app/models/lista_datos.dart';
import 'package:login_app/services/api_service.dart';
import 'package:login_app/super%20usario/cards/cards.dart';
import 'package:login_app/super%20usario/cronogrma/cronograma.dart';
import 'package:login_app/super%20usario/tabla/home_screen.dart';
import 'package:login_app/ROLES/Operaciones/cards2.dart';
import 'package:login_app/ROLES/A.R/art_screen.dart';
import 'package:login_app/ROLES/CONT/Cont_screen.dart';
import 'package:login_app/ROLES/CX/dsi_screen.dart';

/// Identificador del rol/origen para que la navegación entre Tablero, Cronograma,
/// Tablas y Panel siempre regrese a la vista correcta de ese rol.
enum BoardRoleMode { superUsuario, operaciones, ar, cont, cx }

class PanelTrello extends StatefulWidget {
  final String? processName;
  final BoardRoleMode roleMode;

  const PanelTrello({
    Key? key,
    this.processName,
    this.roleMode = BoardRoleMode.superUsuario,
  }) : super(key: key);

  @override
  State<PanelTrello> createState() => _PanelTrelloState();
}

class _PanelTrelloState extends State<PanelTrello> {
  final ApiService _apiService = ApiService();
  final ScrollController _scrollController = ScrollController();
  Timer? _autoRefreshTimer;

  List<GraficaConfiguracion> graficas = [];
  List<ListaDatos> listas = [];
  List<Tarjeta> tarjetas = [];
  String? _currentProcessCollectionName;
  bool _isInitialLoading = true;

  final Map<String, IconData> _filtroIconos = const {
    "lista": Icons.list_alt,
    "miembro": Icons.person,
    "vencimiento": Icons.calendar_today,
    "estado": Icons.flag,
  };

  final List<Color> _listaColores = const [
    Color(0xFF42A5F5),
    Color(0xFFAB47BC),
    Color(0xFFFFCA28),
    Color(0xFFEC407A),
    Color(0xFF26C6DA),
    Color(0xFF26A69A),
    Color(0xFF9CCC65),
    Color(0xFF5C6BC0),
  ];

  final Map<String, Color> _coloresFijosVencimiento = const {
    'Completado (a tiempo)': Colors.green,
    'Completado (con retraso)': Colors.redAccent,
    'Completado (sin fecha)': Colors.lightGreen,
    'Vencido': Colors.red,
    'Por vencer (próximos 2 días)': Colors.orange,
    'Por vencer (más de 2 días)': Colors.blue,
    'Sin fecha': Colors.grey,
  };

  final Map<String, Color> _coloresEstado = const {
    'Pendiente': Colors.orange,
    'En progreso': Colors.blue,
    'Completado': Colors.green,
  };

  @override
  void initState() {
    super.initState();
    _currentProcessCollectionName = widget.processName;
    if (_currentProcessCollectionName != null) {
      _loadInitialData();
    } else {
      _isInitialLoading = false;
    }

    // Refresco silencioso sin recrear Futures ni mostrar spinners que parpadeen
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_currentProcessCollectionName != null && mounted) {
        _refreshDataSilently();
      }
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isInitialLoading = true);
    await _refreshDataSilently(forceSetState: true);
    if (mounted) {
      setState(() => _isInitialLoading = false);
    }
  }

  String _signatureOfData(
    List<ListaDatos> l,
    List<Tarjeta> t,
    List<GraficaConfiguracion> g,
  ) {
    final lSig = l.map((e) => '${e.id}:${e.titulo}').join('|');
    final tSig = t
        .map(
          (e) =>
              '${e.id}:${e.titulo}:${e.estado.name}:${e.miembro}:${e.idLista}:${e.fechaInicio?.millisecondsSinceEpoch}:${e.fechaVencimiento?.millisecondsSinceEpoch}:${e.fechaCompletado?.millisecondsSinceEpoch}',
        )
        .join('|');
    final gSig = g
        .map((e) => '${e.id}:${e.tipoGrafica}:${e.filtro}:${e.periodo}')
        .join('|');
    return '$lSig#$tSig#$gSig';
  }

  Future<void> _refreshDataSilently({bool forceSetState = false}) async {
    if (_currentProcessCollectionName == null) return;
    try {
      final results = await Future.wait([
        _apiService.getLists(_currentProcessCollectionName!),
        _apiService.getCards(_currentProcessCollectionName!),
        _apiService.getGraficas(_currentProcessCollectionName!),
      ]);

      final loadedLists = results[0] as List<ListaDatos>;
      final loadedCards = results[1] as List<Tarjeta>;
      final loadedGraficas = results[2] as List<GraficaConfiguracion>;

      if (!mounted) return;

      final oldSig = _signatureOfData(listas, tarjetas, graficas);
      final newSig = _signatureOfData(loadedLists, loadedCards, loadedGraficas);

      if (forceSetState || oldSig != newSig) {
        setState(() {
          listas = loadedLists;
          tarjetas = loadedCards;
          graficas = loadedGraficas;
        });
      }
    } catch (e) {
      if (forceSetState && mounted) {
        _showErrorSnackbar('Error al cargar datos del panel: $e');
      }
    }
  }

  Future<void> _addGraficaToBackend(GraficaConfiguracion config) async {
    if (_currentProcessCollectionName == null) return;
    try {
      final created = await _apiService.createGrafica(
        _currentProcessCollectionName!,
        config,
      );
      if (created != null && mounted) {
        setState(() {
          graficas.add(created);
        });
      }
    } catch (e) {
      _showErrorSnackbar('Error al crear gráfica: $e');
    }
  }

  Future<void> _updateGraficaInBackend(
    int index,
    GraficaConfiguracion config,
  ) async {
    if (_currentProcessCollectionName == null) return;
    try {
      final updated = await _apiService.updateGrafica(
        _currentProcessCollectionName!,
        config,
      );
      if (updated != null && mounted) {
        setState(() {
          graficas[index] = updated;
        });
      }
    } catch (e) {
      _showErrorSnackbar('Error al actualizar gráfica: $e');
    }
  }

  Future<void> _deleteGraficaFromBackend(int index) async {
    if (_currentProcessCollectionName == null) return;
    final grafica = graficas[index];
    if (grafica.id == null) return;

    try {
      final success = await _apiService.deleteGrafica(
        _currentProcessCollectionName!,
        grafica.id!,
      );
      if (success && mounted) {
        setState(() {
          graficas.removeAt(index);
        });
      }
    } catch (e) {
      _showErrorSnackbar('Error al eliminar gráfica: $e');
    }
  }

  void _showErrorSnackbar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red[800],
      ),
    );
  }

  String _estadoLegible(EstadoTarjeta estado) {
    switch (estado) {
      case EstadoTarjeta.hecho:
        return 'Completado';
      case EstadoTarjeta.en_progreso:
        return 'En progreso';
      case EstadoTarjeta.pendiente:
        return 'Pendiente';
    }
  }

  /// Cálculo 100% síncrono e instantáneo (evita FutureBuilder y parpadeos).
  Map<String, int> _calculateChartDataSync(GraficaConfiguracion config) {
    final String filtro = config.filtro;
    final hoy = DateTime.now();
    final Map<String, int> data = {};

    // Si es gráfica de líneas, podemos mostrar la evolución por fechas dentro del periodo
    // o por categorías si no hay fechas asignadas.
    if (config.tipoGrafica == "lineas") {
      int daysBack = 7;
      if (config.periodo == "Últimas dos semanas") daysBack = 14;
      if (config.periodo == "Mes pasado") daysBack = 30;

      final startRange = DateTime(hoy.year, hoy.month, hoy.day)
          .subtract(Duration(days: daysBack - 1));

      // Filtrar tarjetas relevantes según el filtro o periodo
      final Map<String, int> dateCounts = {};
      final int stepDays = daysBack > 14 ? 3 : (daysBack > 7 ? 2 : 1);

      for (int i = 0; i < daysBack; i += stepDays) {
        final d = startRange.add(Duration(days: i));
        final key = DateFormat('dd/MM').format(d);
        dateCounts[key] = 0;
      }

      bool anyDateMatched = false;
      for (final t in tarjetas) {
        final targetDate =
            t.fechaCompletado ?? t.fechaVencimiento ?? t.fechaInicio;
        if (targetDate != null) {
          final local = targetDate.toLocal();
          if (!local.isBefore(startRange)) {
            final diffDays = local.difference(startRange).inDays;
            final bucketIndex = (diffDays ~/ stepDays) * stepDays;
            final bucketDate = startRange.add(
              Duration(days: bucketIndex.clamp(0, daysBack - 1)),
            );
            final key = DateFormat('dd/MM').format(bucketDate);
            dateCounts[key] = (dateCounts[key] ?? 0) + 1;
            anyDateMatched = true;
          }
        }
      }

      if (anyDateMatched) {
        return dateCounts;
      }
      // Si las tarjetas están fuera de ese rango de fechas, mostramos distribución por categoría
      // para que la gráfica de líneas nunca quede en blanco si hay tarjetas en el tablero.
    }

    if (filtro == "vencimiento") {
      const categoriasVencimiento = [
        'Completado (a tiempo)',
        'Completado (con retraso)',
        'Completado (sin fecha)',
        'Vencido',
        'Por vencer (próximos 2 días)',
        'Por vencer (más de 2 días)',
        'Sin fecha',
      ];

      for (var categoria in categoriasVencimiento) {
        data[categoria] = 0;
      }

      for (var tarjeta in tarjetas) {
        if (tarjeta.estado == EstadoTarjeta.hecho) {
          if (tarjeta.fechaCompletado == null ||
              tarjeta.fechaVencimiento == null) {
            data['Completado (sin fecha)'] =
                (data['Completado (sin fecha)'] ?? 0) + 1;
          } else {
            if (!tarjeta.fechaCompletado!.isAfter(tarjeta.fechaVencimiento!)) {
              data['Completado (a tiempo)'] =
                  (data['Completado (a tiempo)'] ?? 0) + 1;
            } else {
              data['Completado (con retraso)'] =
                  (data['Completado (con retraso)'] ?? 0) + 1;
            }
          }
        } else {
          if (tarjeta.fechaVencimiento == null) {
            data['Sin fecha'] = (data['Sin fecha'] ?? 0) + 1;
          } else if (tarjeta.fechaVencimiento!.isBefore(hoy)) {
            data['Vencido'] = (data['Vencido'] ?? 0) + 1;
          } else {
            final diff = tarjeta.fechaVencimiento!.difference(hoy).inDays + 1;
            if (diff <= 2) {
              data['Por vencer (próximos 2 días)'] =
                  (data['Por vencer (próximos 2 días)'] ?? 0) + 1;
            } else {
              data['Por vencer (más de 2 días)'] =
                  (data['Por vencer (más de 2 días)'] ?? 0) + 1;
            }
          }
        }
      }

      data.removeWhere((key, value) => value == 0);
    } else if (filtro == "lista") {
      for (var lista in listas) {
        if (lista.titulo.isNotEmpty) {
          final count = tarjetas.where((t) => t.idLista == lista.id).length;
          if (count > 0) {
            data[lista.titulo] = count;
          }
        }
      }
    } else if (filtro == "miembro") {
      for (var tarjeta in tarjetas) {
        if (tarjeta.miembro.trim().isEmpty) {
          data["Sin asignar"] = (data["Sin asignar"] ?? 0) + 1;
        } else {
          // Separar miembros múltiples separados por coma para conteo exacto
          final partes = tarjeta.miembro
              .split(',')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty);
          for (final m in partes) {
            data[m] = (data[m] ?? 0) + 1;
          }
        }
      }
      data.removeWhere((key, value) => value == 0);
    } else if (filtro == "estado") {
      for (var tarjeta in tarjetas) {
        final label = _estadoLegible(tarjeta.estado);
        data[label] = (data[label] ?? 0) + 1;
      }
    }

    return data;
  }

  String _tituloGrafica(GraficaConfiguracion config) {
    final filtroNombre = {
          "lista": "Lista",
          "miembro": "Miembro",
          "vencimiento": "Fecha de vencimiento",
          "estado": "Estado",
        }[config.filtro] ??
        config.filtro;

    if (config.tipoGrafica == "lineas") {
      return "Tendencia - $filtroNombre (${config.periodo})";
    }

    final tipoNombre = {
          "barras": "Tarjetas por",
          "circular": "Distribución por",
        }[config.tipoGrafica] ??
        "Gráfica por";

    return "$tipoNombre $filtroNombre";
  }

  Color _colorParaCategoria(
    GraficaConfiguracion config,
    String label,
    int index,
  ) {
    if (config.filtro == "vencimiento") {
      return _coloresFijosVencimiento[label] ??
          _listaColores[index % _listaColores.length];
    }
    if (config.filtro == "estado") {
      return _coloresEstado[label] ??
          _listaColores[index % _listaColores.length];
    }
    return _listaColores[index % _listaColores.length];
  }

  Widget _construirGraficaSync(GraficaConfiguracion config) {
    final datos = _calculateChartDataSync(config);
    switch (config.tipoGrafica) {
      case "barras":
        return _buildBarChart(config, datos);
      case "circular":
        return _buildPieChart(config, datos);
      case "lineas":
        return _buildLineChart(config, datos);
      default:
        return _buildBarChart(config, datos);
    }
  }

  Widget _buildBarChart(GraficaConfiguracion config, Map<String, int> datos) {
    if (datos.isEmpty) {
      return _buildEmptyState('No hay tarjetas registradas para este filtro');
    }

    final labels = datos.keys.toList();
    final valores = datos.values.toList();
    final effectiveColors = List.generate(
      labels.length,
      (i) => _colorParaCategoria(config, labels[i], i),
    );

    final maxVal = valores.fold<int>(0, (a, b) => max(a, b));
    final maxY = max(maxVal.toDouble() + 1, 4.0);

    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.grey[850],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Expanded(
            child: BarChart(
              duration: Duration.zero, // Evita animaciones bruscas o parpadeos
              BarChartData(
                maxY: maxY,
                minY: 0,
                barGroups: List.generate(labels.length, (i) {
                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: valores[i].toDouble(),
                        color: effectiveColors[i],
                        width: 18,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  );
                }),
                barTouchData: BarTouchData(
                  enabled: true,
                  touchCallback: (FlTouchEvent event, BarTouchResponse? response) {
                    if (event is FlTapUpEvent &&
                        response != null &&
                        response.spot != null) {
                      final index = response.spot!.touchedBarGroupIndex;
                      if (index >= 0 &&
                          index < labels.length &&
                          valores[index] > 0) {
                        _mostrarTarjetasDialog(labels[index], config.filtro);
                      }
                    }
                  },
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      return BarTooltipItem(
                        '${labels[groupIndex]}\n${rod.toY.toInt()} tarjeta(s)',
                        const TextStyle(color: Colors.white, fontSize: 12),
                      );
                    },
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: max(1.0, (maxY / 4).floorToDouble()),
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: Colors.white.withValues(alpha: 0.08),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: max(1.0, (maxY / 4).floorToDouble()),
                      getTitlesWidget: (value, meta) {
                        if (value % 1 != 0) return const SizedBox.shrink();
                        return Text(
                          value.toInt().toString(),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(labels.length, (index) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: InkWell(
                    onTap: () =>
                        _mostrarTarjetasDialog(labels[index], config.filtro),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey[800],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: effectiveColors[index],
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${labels[index]} (${valores[index]})',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPieChart(GraficaConfiguracion config, Map<String, int> datos) {
    if (datos.isEmpty) {
      return _buildEmptyState('No hay tarjetas registradas para este filtro');
    }

    final labels = datos.keys.toList();
    final valores = datos.values.toList();
    final total = valores.fold<int>(0, (a, b) => a + b);
    if (total == 0) {
      return _buildEmptyState('No hay datos disponibles');
    }

    final effectiveColors = List.generate(
      labels.length,
      (i) => _colorParaCategoria(config, labels[i], i),
    );

    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.grey[850],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: PieChart(
                  swapAnimationDuration: Duration.zero,
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 24,
                    pieTouchData: PieTouchData(
                      enabled: true,
                      touchCallback:
                          (FlTouchEvent event, PieTouchResponse? response) {
                        if (event is FlTapUpEvent &&
                            response != null &&
                            response.touchedSection != null) {
                          final index =
                              response.touchedSection!.touchedSectionIndex;
                          if (index >= 0 &&
                              index < labels.length &&
                              valores[index] > 0) {
                            _mostrarTarjetasDialog(
                              labels[index],
                              config.filtro,
                            );
                          }
                        }
                      },
                    ),
                    sections: List.generate(labels.length, (i) {
                      final percentage = (valores[i] / total * 100).round();
                      return PieChartSectionData(
                        value: valores[i].toDouble(),
                        color: effectiveColors[i],
                        radius: 65,
                        title: valores[i] > 0 ? '$percentage%' : '',
                        titleStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List.generate(labels.length, (i) {
                  return InkWell(
                    onTap: () =>
                        _mostrarTarjetasDialog(labels[i], config.filtro),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: effectiveColors[i],
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${labels[i]} (${valores[i]})',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLineChart(GraficaConfiguracion config, Map<String, int> datos) {
    if (datos.isEmpty) {
      return _buildEmptyState('No hay datos para mostrar en la línea de tiempo');
    }

    final labels = datos.keys.toList();
    final valores = datos.values.toList();

    final spots = List.generate(
      labels.length,
      (i) => FlSpot(i.toDouble(), valores[i].toDouble()),
    );
    final maxVal = valores.fold<int>(0, (a, b) => max(a, b));
    final maxY = max(maxVal.toDouble() + 1, 4.0);
    final yInterval = max(1.0, (maxY / 4).floorToDouble());

    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.fromLTRB(12, 16, 16, 8),
      decoration: BoxDecoration(
        color: Colors.grey[850],
        borderRadius: BorderRadius.circular(12),
      ),
      child: LineChart(
        duration: Duration.zero,
        LineChartData(
          minX: 0,
          maxX: max(0.0, (labels.length - 1).toDouble()),
          minY: 0,
          maxY: maxY,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: yInterval,
            getDrawingHorizontalLine: (value) => FlLine(
              color: Colors.white.withValues(alpha: 0.1),
              strokeWidth: 1,
            ),
          ),
          lineTouchData: LineTouchData(
            enabled: true,
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (List<LineBarSpot> touchedSpots) {
                return touchedSpots.map((spot) {
                  final index = spot.x.toInt().clamp(0, labels.length - 1);
                  return LineTooltipItem(
                    '${labels[index]}\n${spot.y.toInt()} tarjeta(s)',
                    const TextStyle(color: Colors.white, fontSize: 12),
                  );
                }).toList();
              },
            ),
          ),
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 1,
                reservedSize: 28,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index >= 0 && index < labels.length) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        labels[index],
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: yInterval,
                reservedSize: 28,
                getTitlesWidget: (value, meta) {
                  if (value % 1 != 0) return const SizedBox.shrink();
                  return Text(
                    value.toInt().toString(),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                    ),
                  );
                },
              ),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: labels.length > 2,
              preventCurveOverShooting: true,
              color: Colors.greenAccent,
              barWidth: 3,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, percent, barData, index) =>
                    FlDotCirclePainter(
                  radius: 4,
                  color: Colors.greenAccent,
                  strokeWidth: 2,
                  strokeColor: Colors.white,
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  colors: [
                    Colors.greenAccent.withValues(alpha: 0.3),
                    Colors.transparent,
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _mostrarTarjetasDialog(String categoria, String filtro) {
    final tarjetasFiltradas = _filterCardsByCategory(categoria, filtro);
    if (tarjetasFiltradas.isEmpty) {
      _showErrorSnackbar('No hay tarjetas en la categoría "$categoria"');
      return;
    }

    showDialog(
      context: context,
      builder: (_) => _CardsDialog(
        categoria: categoria,
        tarjetas: tarjetasFiltradas,
        listas: listas,
      ),
    );
  }

  List<Tarjeta> _filterCardsByCategory(String categoria, String filtro) {
    final hoy = DateTime.now();
    return tarjetas.where((t) {
      switch (filtro) {
        case "vencimiento":
          return _filterByDueDate(t, categoria, hoy);
        case "lista":
          return listas.any((l) => l.titulo == categoria && t.idLista == l.id);
        case "miembro":
          if (categoria == "Sin asignar") return t.miembro.trim().isEmpty;
          final partes = t.miembro
              .split(',')
              .map((s) => s.trim().toLowerCase())
              .toList();
          return partes.contains(categoria.toLowerCase()) ||
              t.miembro == categoria;
        case "estado":
          return _estadoLegible(t.estado) == categoria ||
              t.estado.name == categoria;
        default:
          return false;
      }
    }).toList();
  }

  bool _filterByDueDate(Tarjeta t, String categoria, DateTime hoy) {
    if (categoria == 'Completado (a tiempo)') {
      return t.estado == EstadoTarjeta.hecho &&
          t.fechaCompletado != null &&
          t.fechaVencimiento != null &&
          !t.fechaCompletado!.isAfter(t.fechaVencimiento!);
    } else if (categoria == 'Completado (con retraso)') {
      return t.estado == EstadoTarjeta.hecho &&
          t.fechaCompletado != null &&
          t.fechaVencimiento != null &&
          t.fechaCompletado!.isAfter(t.fechaVencimiento!);
    } else if (categoria == 'Completado (sin fecha)') {
      return t.estado == EstadoTarjeta.hecho &&
          (t.fechaCompletado == null || t.fechaVencimiento == null);
    } else if (categoria == 'Vencido') {
      return t.estado != EstadoTarjeta.hecho &&
          t.fechaVencimiento != null &&
          t.fechaVencimiento!.isBefore(hoy);
    } else if (categoria == 'Por vencer (próximos 2 días)') {
      return t.estado != EstadoTarjeta.hecho &&
          t.fechaVencimiento != null &&
          !t.fechaVencimiento!.isBefore(hoy) &&
          (t.fechaVencimiento!.difference(hoy).inDays + 1) <= 2;
    } else if (categoria == 'Por vencer (más de 2 días)') {
      return t.estado != EstadoTarjeta.hecho &&
          t.fechaVencimiento != null &&
          !t.fechaVencimiento!.isBefore(hoy) &&
          (t.fechaVencimiento!.difference(hoy).inDays + 1) > 2;
    } else if (categoria == 'Sin fecha') {
      return t.estado != EstadoTarjeta.hecho && t.fechaVencimiento == null;
    }
    return false;
  }

  void _mostrarDialogoConfiguracion({bool editar = false, int? index}) {
    String tipo = editar ? graficas[index!].tipoGrafica : "barras";
    String filtro = editar ? graficas[index!].filtro : "lista";
    String periodo = editar ? graficas[index!].periodo : "Semana pasada";

    if (!["barras", "circular", "lineas"].contains(tipo)) tipo = "barras";
    if (!["lista", "miembro", "vencimiento", "estado"].contains(filtro)) {
      filtro = "lista";
    }
    if (!["Semana pasada", "Últimas dos semanas", "Mes pasado"]
        .contains(periodo)) {
      periodo = "Semana pasada";
    }

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (dialogContext, setStateDialog) {
          return AlertDialog(
            backgroundColor: const Color(0xFF3A3A3A),
            title: Text(
              editar ? "Editar gráfica" : "Añadir gráfica",
              style: const TextStyle(color: Colors.white),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: tipo,
                  dropdownColor: const Color(0xFF3A3A3A),
                  decoration: const InputDecoration(
                    labelText: "Tipo de gráfica",
                    labelStyle: TextStyle(color: Colors.white70),
                  ),
                  style: const TextStyle(color: Colors.white),
                  items: const [
                    DropdownMenuItem(
                      value: "barras",
                      child: Row(
                        children: [
                          Icon(Icons.bar_chart, color: Colors.white),
                          SizedBox(width: 8),
                          Text("Barras"),
                        ],
                      ),
                    ),
                    DropdownMenuItem(
                      value: "circular",
                      child: Row(
                        children: [
                          Icon(Icons.pie_chart, color: Colors.white),
                          SizedBox(width: 8),
                          Text("Circular"),
                        ],
                      ),
                    ),
                    DropdownMenuItem(
                      value: "lineas",
                      child: Row(
                        children: [
                          Icon(Icons.show_chart, color: Colors.white),
                          SizedBox(width: 8),
                          Text("Líneas"),
                        ],
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    setStateDialog(() {
                      tipo = value!;
                      if (tipo != "lineas") periodo = "Semana pasada";
                    });
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: filtro,
                  dropdownColor: const Color(0xFF3A3A3A),
                  decoration: const InputDecoration(
                    labelText: "Filtrar por",
                    labelStyle: TextStyle(color: Colors.white70),
                  ),
                  style: const TextStyle(color: Colors.white),
                  items: const [
                    DropdownMenuItem(
                      value: "lista",
                      child: Row(
                        children: [
                          Icon(Icons.list_alt, color: Colors.white),
                          SizedBox(width: 8),
                          Text("Lista"),
                        ],
                      ),
                    ),
                    DropdownMenuItem(
                      value: "miembro",
                      child: Row(
                        children: [
                          Icon(Icons.person, color: Colors.white),
                          SizedBox(width: 8),
                          Text("Miembro / Área"),
                        ],
                      ),
                    ),
                    DropdownMenuItem(
                      value: "vencimiento",
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today, color: Colors.white),
                          SizedBox(width: 8),
                          Text("Fecha de vencimiento"),
                        ],
                      ),
                    ),
                    DropdownMenuItem(
                      value: "estado",
                      child: Row(
                        children: [
                          Icon(Icons.flag, color: Colors.white),
                          SizedBox(width: 8),
                          Text("Estado"),
                        ],
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    setStateDialog(() {
                      filtro = value!;
                    });
                  },
                ),
                if (tipo == "lineas") ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: periodo,
                    dropdownColor: const Color(0xFF3A3A3A),
                    decoration: const InputDecoration(
                      labelText: "Periodo de tiempo",
                      labelStyle: TextStyle(color: Colors.white70),
                    ),
                    style: const TextStyle(color: Colors.white),
                    items: const [
                      DropdownMenuItem(
                        value: "Semana pasada",
                        child: Text("Semana pasada (7 días)"),
                      ),
                      DropdownMenuItem(
                        value: "Últimas dos semanas",
                        child: Text("Últimas dos semanas (14 días)"),
                      ),
                      DropdownMenuItem(
                        value: "Mes pasado",
                        child: Text("Mes pasado (30 días)"),
                      ),
                    ],
                    onChanged: (value) {
                      setStateDialog(() {
                        periodo = value!;
                      });
                    },
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                child: const Text(
                  "Cancelar",
                  style: TextStyle(color: Colors.white70),
                ),
                onPressed: () => Navigator.pop(dialogContext),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red[800],
                  foregroundColor: Colors.white,
                ),
                child: Text(editar ? "Guardar" : "Añadir"),
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  if (editar) {
                    final config = graficas[index!];
                    config.tipoGrafica = tipo;
                    config.filtro = filtro;
                    config.periodo = periodo;
                    await _updateGraficaInBackend(index, config);
                  } else {
                    final nuevaGrafica = GraficaConfiguracion(
                      tipoGrafica: tipo,
                      filtro: filtro,
                      periodo: periodo,
                    );
                    await _addGraficaToBackend(nuevaGrafica);
                  }
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBoardScreenForRole() {
    switch (widget.roleMode) {
      case BoardRoleMode.operaciones:
        return TableroScreen22(processName: _currentProcessCollectionName);
      case BoardRoleMode.ar:
        return ARTScreen(processName: _currentProcessCollectionName);
      case BoardRoleMode.cont:
        return CONTScreen(processName: _currentProcessCollectionName);
      case BoardRoleMode.cx:
        return DSIScreen(processName: _currentProcessCollectionName);
      case BoardRoleMode.superUsuario:
        return TableroScreen(processName: _currentProcessCollectionName);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF2E2E2E),
      appBar: AppBar(
        backgroundColor: Colors.black,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          tooltip: 'Volver al Tablero',
          onPressed: () {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => _buildBoardScreenForRole()),
            );
          },
        ),
        title: Text(
          "Panel de Gráficas - ${_currentProcessCollectionName ?? ''}",
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Actualizar gráficas',
            onPressed: () => _refreshDataSilently(forceSetState: true),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.menu, color: Colors.white),
            onSelected: (String value) {
              if (_currentProcessCollectionName == null) {
                _showErrorSnackbar('No hay proceso seleccionado');
                return;
              }
              if (value == 'tablero') {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => _buildBoardScreenForRole()),
                );
              } else if (value == 'cronograma') {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PlannerScreen(
                      processName: _currentProcessCollectionName,
                      roleMode: widget.roleMode,
                    ),
                  ),
                );
              } else if (value == 'tablas') {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => KanbanTaskManager(
                      processName: _currentProcessCollectionName,
                      roleMode: widget.roleMode,
                    ),
                  ),
                );
              }
            },
            itemBuilder: (BuildContext context) => const [
              PopupMenuItem<String>(
                value: 'tablero',
                child: Text('Tablero Kanban'),
              ),
              PopupMenuItem<String>(
                value: 'cronograma',
                child: Text('Cronograma'),
              ),
              PopupMenuItem<String>(
                value: 'tablas',
                child: Text('Tablas'),
              ),
            ],
          ),
        ],
      ),
      body: _isInitialLoading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.redAccent),
            )
          : Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  // Resumen rápido de métricas del proceso en la parte superior
                  _buildSummaryStrip(),
                  const SizedBox(height: 12),
                  Expanded(
                    child: graficas.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.insert_chart_outlined,
                                  color: Colors.white38,
                                  size: 64,
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  "Añade una gráfica para visualizar el avance del proceso",
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.red[800],
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 12,
                                    ),
                                  ),
                                  icon: const Icon(Icons.add),
                                  onPressed: () =>
                                      _mostrarDialogoConfiguracion(),
                                  label: const Text('Crear primera gráfica'),
                                ),
                              ],
                            ),
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              final crossAxisCount =
                                  constraints.maxWidth > 900 ? 2 : 1;
                              final aspectRatio =
                                  constraints.maxWidth > 900 ? 1.65 : 1.45;

                              return GridView.builder(
                                controller: _scrollController,
                                itemCount: graficas.length,
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: crossAxisCount,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                  childAspectRatio: aspectRatio,
                                ),
                                itemBuilder: (context, index) {
                                  final config = graficas[index];
                                  return Card(
                                    key: ValueKey(config.id ?? index),
                                    color: const Color(0xFF3A3A3A),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    elevation: 4,
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(
                                                _filtroIconos[config.filtro] ??
                                                    Icons.bar_chart,
                                                color: Colors.redAccent,
                                                size: 20,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  _tituloGrafica(config),
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 15,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.edit,
                                                  color: Colors.white70,
                                                  size: 20,
                                                ),
                                                tooltip: 'Editar gráfica',
                                                onPressed: () =>
                                                    _mostrarDialogoConfiguracion(
                                                  editar: true,
                                                  index: index,
                                                ),
                                              ),
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.delete_outline,
                                                  color: Colors.redAccent,
                                                  size: 20,
                                                ),
                                                tooltip: 'Eliminar gráfica',
                                                onPressed: () =>
                                                    _deleteGraficaFromBackend(
                                                        index),
                                              ),
                                            ],
                                          ),
                                          Expanded(
                                            child: _construirGraficaSync(config),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.red[800],
        foregroundColor: Colors.white,
        onPressed: () => _mostrarDialogoConfiguracion(),
        icon: const Icon(Icons.add_chart),
        label: const Text('Nueva Gráfica'),
      ),
    );
  }

  Widget _buildSummaryStrip() {
    final total = tarjetas.length;
    final hechas =
        tarjetas.where((t) => t.estado == EstadoTarjeta.hecho).length;
    final enProgreso =
        tarjetas.where((t) => t.estado == EstadoTarjeta.en_progreso).length;
    final pendientes =
        tarjetas.where((t) => t.estado == EstadoTarjeta.pendiente).length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF3A3A3A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Wrap(
        spacing: 24,
        runSpacing: 8,
        alignment: WrapAlignment.spaceEvenly,
        children: [
          _buildMetricBadge('Total Tareas', '$total', Colors.white),
          _buildMetricBadge('Completadas', '$hechas', Colors.greenAccent),
          _buildMetricBadge('En Progreso', '$enProgreso', Colors.lightBlueAccent),
          _buildMetricBadge('Pendientes', '$pendientes', Colors.orangeAccent),
          _buildMetricBadge('Listas / Etapas', '${listas.length}', Colors.purpleAccent),
        ],
      ),
    );
  }

  Widget _buildMetricBadge(String label, String value, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ],
    );
  }
}

Widget _buildEmptyState(String message) {
  return Container(
    margin: const EdgeInsets.only(top: 4),
    decoration: BoxDecoration(
      color: Colors.grey[850],
      borderRadius: BorderRadius.circular(12),
    ),
    child: Center(
      child: Text(
        message,
        style: const TextStyle(color: Colors.white70, fontSize: 14),
        textAlign: TextAlign.center,
      ),
    ),
  );
}

class _CardsDialog extends StatelessWidget {
  final String categoria;
  final List<Tarjeta> tarjetas;
  final List<ListaDatos> listas;

  const _CardsDialog({
    required this.categoria,
    required this.tarjetas,
    required this.listas,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.grey[900],
      title: Text(
        'Tarjetas - $categoria (${tarjetas.length})',
        style: const TextStyle(color: Colors.white),
      ),
      content: SizedBox(
        width: 420,
        height: 450,
        child: tarjetas.isEmpty
            ? const Center(
                child: Text(
                  'No hay tarjetas en esta categoría',
                  style: TextStyle(color: Colors.white70),
                ),
              )
            : ListView.builder(
                itemCount: tarjetas.length,
                itemBuilder: (context, index) {
                  final tarjeta = tarjetas[index];
                  final lista = listas.firstWhere(
                    (l) => l.id == tarjeta.idLista,
                    orElse: () => ListaDatos(id: '', titulo: 'Sin lista'),
                  );

                  return Card(
                    color: Colors.grey[800],
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      title: Text(
                        tarjeta.titulo,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            'Lista: ${lista.titulo}',
                            style: const TextStyle(color: Colors.white70),
                          ),
                          if (tarjeta.miembro.isNotEmpty)
                            Text(
                              'Miembro: ${tarjeta.miembro}',
                              style: const TextStyle(color: Colors.white70),
                            ),
                          if (tarjeta.fechaVencimiento != null)
                            Text(
                              'Vence: ${DateFormat('dd/MM/yyyy').format(tarjeta.fechaVencimiento!)}',
                              style: const TextStyle(color: Colors.white70),
                            ),
                          Text(
                            tarjeta.tiempoRestanteCalculado['text'],
                            style: TextStyle(
                              color: tarjeta.tiempoRestanteCalculado['color'],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}
