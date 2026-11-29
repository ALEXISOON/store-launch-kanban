import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:login_app/models/lista_datos.dart';
import 'package:login_app/models/process.dart';
import 'package:login_app/models/tarjeta.dart';
import 'package:login_app/services/api_service.dart';
import 'package:login_app/super%20usario/cronogrma/cronograma.dart';
import 'package:login_app/super%20usario/panel/panel_graficas.dart';
import 'package:login_app/super%20usario/tabla/home_screen.dart';

class DepartmentBoardView extends StatefulWidget {
  final String? processName;
  final String departmentTitle;
  final List<String> matchKeywords;
  final BoardRoleMode roleMode;
  final Widget Function() fallbackDashboardBuilder;

  const DepartmentBoardView({
    super.key,
    required this.processName,
    required this.departmentTitle,
    required this.matchKeywords,
    required this.roleMode,
    required this.fallbackDashboardBuilder,
  });

  @override
  State<DepartmentBoardView> createState() => _DepartmentBoardViewState();
}

class _DepartmentBoardViewState extends State<DepartmentBoardView> {
  final ApiService _apiService = ApiService();
  final ScrollController _horizontalScrollController = ScrollController();
  Timer? _refreshTimer;

  List<ListaDatos> listas = [];
  List<List<Tarjeta>> tarjetasPorLista = [];
  Map<String, int> _listIdToIndexMap = {};
  Process? _currentProcessDetails;
  String? _currentProcessCollectionName;
  bool _isLoading = true;
  bool _filterByDepartmentOnly = true;

  @override
  void initState() {
    super.initState();
    _currentProcessCollectionName = widget.processName;
    _loadInitialData();

    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && _currentProcessCollectionName != null) {
        _loadDataSilently();
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _horizontalScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    await _loadDataSilently(forceSetState: true);
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadDataSilently({bool forceSetState = false}) async {
    if (_currentProcessCollectionName == null) return;
    try {
      final results = await Future.wait([
        _apiService.getProcessByName(_currentProcessCollectionName!),
        _apiService.getLists(_currentProcessCollectionName!),
        _apiService.getCards(_currentProcessCollectionName!),
      ]);

      if (!mounted) return;

      final process = results[0] as Process?;
      final loadedLists = results[1] as List<ListaDatos>;
      final loadedCards = results[2] as List<Tarjeta>;

      setState(() {
        _currentProcessDetails = process;
        listas = loadedLists;
        _listIdToIndexMap = {
          for (int i = 0; i < loadedLists.length; i++) loadedLists[i].id: i,
        };
        tarjetasPorLista = List.generate(loadedLists.length, (_) => []);

        for (final card in loadedCards) {
          final listIndex = _listIdToIndexMap[card.idLista];
          if (listIndex != null && listIndex < tarjetasPorLista.length) {
            tarjetasPorLista[listIndex].add(card);
          } else if (tarjetasPorLista.isNotEmpty) {
            tarjetasPorLista[0].add(card);
          }
        }
      });
    } catch (e) {
      if (forceSetState && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al cargar datos: $e'),
            backgroundColor: Colors.red[800],
          ),
        );
      }
    }
  }

  bool _matchesDepartment(Tarjeta tarjeta) {
    if (!_filterByDepartmentOnly) return true;
    final raw = tarjeta.miembro.trim().toLowerCase();
    if (raw.isEmpty) return false;
    final parts = raw.split(',').map((m) => m.trim()).toList();
    for (final kw in widget.matchKeywords) {
      final k = kw.toLowerCase();
      if (raw == k || raw.contains(k) || parts.contains(k)) {
        return true;
      }
    }
    return false;
  }

  List<List<Tarjeta>> _getFilteredCardsPerList() {
    return List.generate(listas.length, (i) {
      return tarjetasPorLista[i].where(_matchesDepartment).toList();
    });
  }

  Future<void> _actualizarEstadoTarjeta(
    Tarjeta tarjeta,
    EstadoTarjeta nuevoEstado,
  ) async {
    if (_currentProcessCollectionName == null) return;
    try {
      final tarjetaActualizada = tarjeta.copyWith(
        estado: nuevoEstado,
        fechaCompletado:
            nuevoEstado == EstadoTarjeta.hecho ? DateTime.now() : null,
      );

      final updated = await _apiService.updateCard(
        _currentProcessCollectionName!,
        tarjetaActualizada,
      );

      if (updated != null && mounted) {
        setState(() {
          final listIndex = _listIdToIndexMap[tarjeta.idLista];
          if (listIndex != null) {
            final cardIndex = tarjetasPorLista[listIndex]
                .indexWhere((t) => t.id == tarjeta.id);
            if (cardIndex != -1) {
              tarjetasPorLista[listIndex][cardIndex] = updated;
            }
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error al actualizar la tarjeta'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Color _getColorForEstado(EstadoTarjeta estado) {
    switch (estado) {
      case EstadoTarjeta.hecho:
        return Colors.green;
      case EstadoTarjeta.en_progreso:
        return Colors.orange;
      case EstadoTarjeta.pendiente:
        return Colors.grey;
    }
  }

  String _getEstadoText(EstadoTarjeta estado) {
    switch (estado) {
      case EstadoTarjeta.hecho:
        return 'Completado';
      case EstadoTarjeta.en_progreso:
        return 'En progreso';
      case EstadoTarjeta.pendiente:
        return 'Pendiente';
    }
  }

  void _mostrarDetallesTarjeta(Tarjeta tarjeta) {
    final tiempoInfo = tarjeta.tiempoRestanteCalculado;
    final tiempoTexto = tiempoInfo['text'];
    EstadoTarjeta estadoSeleccionado = tarjeta.estado;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text(
                tarjeta.titulo,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Tiempo: $tiempoTexto'),
                    const SizedBox(height: 8),
                    if (tarjeta.miembro.isNotEmpty)
                      Text('Responsable: ${tarjeta.miembro}'),
                    if (tarjeta.descripcion.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Text('Descripción: ${tarjeta.descripcion}'),
                      ),
                    if (tarjeta.fechaInicio != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6.0),
                        child: Text(
                          'Inicio: ${DateFormat('dd/MM/yyyy').format(tarjeta.fechaInicio!)}',
                        ),
                      ),
                    if (tarjeta.fechaVencimiento != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text(
                          'Vencimiento: ${DateFormat('dd/MM/yyyy').format(tarjeta.fechaVencimiento!)}',
                        ),
                      ),
                    if (tarjeta.fechaCompletado != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text(
                          'Completado: ${DateFormat('dd/MM/yyyy HH:mm').format(tarjeta.fechaCompletado!)}',
                        ),
                      ),
                    const SizedBox(height: 14),
                    const Text(
                      'Actualizar Estado:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<EstadoTarjeta>(
                      value: estadoSeleccionado,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: EstadoTarjeta.pendiente,
                          child: Text('Pendiente'),
                        ),
                        DropdownMenuItem(
                          value: EstadoTarjeta.en_progreso,
                          child: Text('En progreso'),
                        ),
                        DropdownMenuItem(
                          value: EstadoTarjeta.hecho,
                          child: Text('Completado'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setStateDialog(() => estadoSeleccionado = val);
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cerrar'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red[800],
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    _actualizarEstadoTarjeta(tarjeta, estadoSeleccionado);
                  },
                  child: const Text('Guardar Estado'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredCards = _getFilteredCardsPerList();
    final totalFiltered =
        filteredCards.fold<int>(0, (sum, list) => sum + list.length);

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        backgroundColor: Colors.black,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          tooltip: 'Volver',
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => widget.fallbackDashboardBuilder(),
                ),
              );
            }
          },
        ),
        title: Text(
          'Tareas ${widget.departmentTitle} - ${widget.processName ?? ''}',
          style: const TextStyle(color: Colors.white, fontSize: 17),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: FilterChip(
              label: Text(
                _filterByDepartmentOnly
                    ? 'Solo ${widget.departmentTitle}'
                    : 'Todas las áreas',
                style: TextStyle(
                  color: _filterByDepartmentOnly ? Colors.white : Colors.black,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              selected: _filterByDepartmentOnly,
              selectedColor: Colors.red[800],
              backgroundColor: Colors.grey[300],
              checkmarkColor: Colors.white,
              onSelected: (val) {
                setState(() => _filterByDepartmentOnly = val);
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Actualizar tablero',
            onPressed: () => _loadDataSilently(forceSetState: true),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.menu, color: Colors.white),
            onSelected: (String value) {
              if (_currentProcessCollectionName == null) return;
              if (value == 'cronograma') {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => PlannerScreen(
                      processName: _currentProcessCollectionName,
                      roleMode: widget.roleMode,
                    ),
                  ),
                );
              } else if (value == 'panel') {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => PanelTrello(
                      processName: _currentProcessCollectionName,
                      roleMode: widget.roleMode,
                    ),
                  ),
                );
              } else if (value == 'tablas') {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => KanbanTaskManager(
                      processName: _currentProcessCollectionName,
                      roleMode: widget.roleMode,
                    ),
                  ),
                );
              }
            },
            itemBuilder: (BuildContext context) => const [
              PopupMenuItem<String>(
                value: 'cronograma',
                child:
                    Text('Cronograma', style: TextStyle(color: Colors.black)),
              ),
              PopupMenuItem<String>(
                value: 'tablas',
                child: Text('Tablas', style: TextStyle(color: Colors.black)),
              ),
              PopupMenuItem<String>(
                value: 'panel',
                child: Text('Panel de Gráficas',
                    style: TextStyle(color: Colors.black)),
              ),
            ],
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : totalFiltered == 0
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.assignment_turned_in_outlined,
                        size: 64,
                        color: Colors.grey[500],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _filterByDepartmentOnly
                            ? 'No hay tareas asignadas a "${widget.departmentTitle}" en este proceso.'
                            : 'No hay tareas registradas en este proceso.',
                        style: TextStyle(fontSize: 16, color: Colors.grey[700]),
                      ),
                      if (_filterByDepartmentOnly) ...[
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red[800],
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.visibility),
                          label: const Text('Ver todas las tareas del proceso'),
                          onPressed: () {
                            setState(() => _filterByDepartmentOnly = false);
                          },
                        ),
                      ],
                    ],
                  ),
                )
              : ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: {
                      PointerDeviceKind.touch,
                      PointerDeviceKind.mouse,
                      PointerDeviceKind.trackpad,
                    },
                  ),
                  child: Scrollbar(
                    controller: _horizontalScrollController,
                    thumbVisibility: true,
                    trackVisibility: true,
                    child: SingleChildScrollView(
                      controller: _horizontalScrollController,
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.all(12.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (int i = 0; i < listas.length; i++)
                            if (filteredCards[i].isNotEmpty)
                              _buildLista(listas[i], filteredCards[i]),
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }

  Widget _buildLista(ListaDatos lista, List<Tarjeta> tarjetas) {
    return Container(
      width: 310,
      margin: const EdgeInsets.only(right: 12.0),
      padding: const EdgeInsets.all(10.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: Colors.grey[300]!),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    lista.titulo,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.red[800],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${tarjetas.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          const SizedBox(height: 6),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: tarjetas.length,
              itemBuilder: (context, index) {
                final tarjeta = tarjetas[index];
                return GestureDetector(
                  onTap: () => _mostrarDetallesTarjeta(tarjeta),
                  child: Card(
                    elevation: 2,
                    margin: const EdgeInsets.symmetric(vertical: 5.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 5,
                          decoration: BoxDecoration(
                            color: _getColorForEstado(tarjeta.estado),
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(4),
                              topRight: Radius.circular(4),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(10.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      final nuevoEstado =
                                          tarjeta.estado == EstadoTarjeta.hecho
                                              ? EstadoTarjeta.pendiente
                                              : EstadoTarjeta.hecho;
                                      _actualizarEstadoTarjeta(
                                        tarjeta,
                                        nuevoEstado,
                                      );
                                    },
                                    child: Container(
                                      width: 24,
                                      height: 24,
                                      margin: const EdgeInsets.only(right: 8),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: tarjeta.estado ==
                                                EstadoTarjeta.hecho
                                            ? Colors.green
                                            : Colors.grey[200],
                                        border: Border.all(
                                          color: tarjeta.estado ==
                                                  EstadoTarjeta.hecho
                                              ? Colors.green
                                              : Colors.grey,
                                        ),
                                      ),
                                      child:
                                          tarjeta.estado == EstadoTarjeta.hecho
                                              ? const Icon(
                                                  Icons.check,
                                                  size: 16,
                                                  color: Colors.white,
                                                )
                                              : null,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      tarjeta.titulo,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        decoration: tarjeta.estado ==
                                                EstadoTarjeta.hecho
                                            ? TextDecoration.lineThrough
                                            : TextDecoration.none,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (tarjeta.miembro.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6.0),
                                  child: Text(
                                    'Área: ${tarjeta.miembro}',
                                    style: TextStyle(
                                      color: Colors.grey[700],
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              if (tarjeta.fechaVencimiento != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4.0),
                                  child: Text(
                                    tarjeta.tiempoRestanteCalculado['text'],
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
