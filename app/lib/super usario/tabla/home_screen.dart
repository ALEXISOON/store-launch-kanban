import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:login_app/services/http_client.dart' as http;
import 'package:intl/intl.dart';
import 'package:login_app/config/api_config.dart';
import 'package:login_app/super%20usario/cards/cards.dart';
import 'package:login_app/super%20usario/cronogrma/cronograma.dart';
import 'package:login_app/super%20usario/panel/panel_graficas.dart';
import 'package:login_app/ROLES/Operaciones/cards2.dart';
import 'package:login_app/ROLES/A.R/art_screen.dart';
import 'package:login_app/ROLES/CONT/Cont_screen.dart';
import 'package:login_app/ROLES/CX/dsi_screen.dart';

final Color primaryColor = const Color.fromARGB(255, 183, 28, 28);
final Color secondaryColor = Colors.white;
final Color backgroundColor = const Color(0xFFf5f5f5);
final Color textColor = Colors.black;
final Color lightGrey = const Color(0xFFe0e0e0);
final Color mediumGrey = const Color(0xFF9e9e9e);
final Color darkGrey = const Color(0xFF616161);

class KanbanTaskManager extends StatefulWidget {
  final String? processName;
  final BoardRoleMode roleMode;

  const KanbanTaskManager({
    super.key,
    this.processName,
    this.roleMode = BoardRoleMode.superUsuario,
  });

  @override
  State<KanbanTaskManager> createState() => _KanbanTaskManagerState();
}

class _KanbanTaskManagerState extends State<KanbanTaskManager> {
  List<Map<String, dynamic>> tasks = [];
  List<Map<String, dynamic>> listas = [];
  final String baseUrl = ApiConfig.baseUrl;

  String? estadoFiltro;
  String? listaFiltro;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _loadDataSilently(forceSetState: true);

    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted) {
        _loadDataSilently();
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadDataSilently({bool forceSetState = false}) async {
    if (widget.processName == null) return;
    try {
      final encoded = Uri.encodeComponent(widget.processName!);
      final results = await Future.wait([
        http.get(Uri.parse('$baseUrl/procesos/$encoded/cards')),
        http.get(Uri.parse('$baseUrl/procesos/$encoded/lists')),
      ]);

      if (!mounted) return;
      if (results[0].statusCode == 200 && results[1].statusCode == 200) {
        final newTasks =
            List<Map<String, dynamic>>.from(json.decode(results[0].body));
        final newLists =
            List<Map<String, dynamic>>.from(json.decode(results[1].body));

        if (forceSetState ||
            json.encode(tasks) != json.encode(newTasks) ||
            json.encode(listas) != json.encode(newLists)) {
          setState(() {
            tasks = newTasks;
            listas = newLists;
          });
        }
      }
    } catch (e) {
      if (forceSetState && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al cargar tabla: $e'),
            backgroundColor: Colors.red[800],
          ),
        );
      }
    }
  }

  Future<String?> _ensureDefaultListExists() async {
    if (listas.isNotEmpty) {
      return listas.first['_id']?.toString();
    }
    if (widget.processName == null) return null;
    try {
      final encoded = Uri.encodeComponent(widget.processName!);
      final response = await http.post(
        Uri.parse('$baseUrl/procesos/$encoded/lists'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'titulo': 'Lista de tareas'}),
      );
      if (response.statusCode == 201) {
        final created = json.decode(response.body);
        await _loadDataSilently(forceSetState: true);
        return created['_id']?.toString();
      }
    } catch (_) {}
    return null;
  }

  Future<void> addList(String titulo) async {
    if (widget.processName == null || titulo.trim().isEmpty) return;
    final encoded = Uri.encodeComponent(widget.processName!);
    final response = await http.post(
      Uri.parse('$baseUrl/procesos/$encoded/lists'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'titulo': titulo.trim()}),
    );
    if (response.statusCode == 201 && mounted) {
      await _loadDataSilently(forceSetState: true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lista "$titulo" creada exitosamente'),
          backgroundColor: Colors.green[700],
        ),
      );
    }
  }

  Future<void> addTask({
    required String title,
    required String descripcion,
    required String estado,
    required String idLista,
    required String miembro,
    DateTime? fechaInicio,
    DateTime? fechaVencimiento,
  }) async {
    if (widget.processName == null) return;
    final encoded = Uri.encodeComponent(widget.processName!);
    final url = Uri.parse('$baseUrl/procesos/$encoded/cards');
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'titulo': title,
        'descripcion': descripcion,
        'estado': estado,
        'idLista': idLista,
        'miembro': miembro,
        'fechaInicio': fechaInicio?.toUtc().toIso8601String(),
        'fechaVencimiento': fechaVencimiento?.toUtc().toIso8601String(),
      }),
    );

    if (response.statusCode == 201 && mounted) {
      await _loadDataSilently(forceSetState: true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tarea "$title" creada exitosamente'),
          backgroundColor: Colors.green[700],
        ),
      );
    }
  }

  Future<void> updateTaskFull(
    String id,
    Map<String, dynamic> payload,
  ) async {
    if (widget.processName == null) return;
    final encoded = Uri.encodeComponent(widget.processName!);
    final url = Uri.parse('$baseUrl/procesos/$encoded/cards/$id');
    final response = await http.put(
      url,
      headers: {'Content-Type': 'application/json'},
      body: json.encode(payload),
    );

    if (response.statusCode == 200 && mounted) {
      await _loadDataSilently(forceSetState: true);
    }
  }

  Future<void> updateTask(String id, String nuevoEstado) async {
    await updateTaskFull(id, {
      'estado': nuevoEstado,
      'fechaCompletado':
          nuevoEstado == 'hecho' ? DateTime.now().toUtc().toIso8601String() : null,
    });
  }

  Future<void> deleteTask(String id) async {
    if (widget.processName == null) return;
    final encoded = Uri.encodeComponent(widget.processName!);
    final url = Uri.parse('$baseUrl/procesos/$encoded/cards/$id');
    final response = await http.delete(url);

    if (response.statusCode == 200 && mounted) {
      await _loadDataSilently(forceSetState: true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tarea eliminada correctamente'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  String getTituloListaPorId(String? idLista) {
    final lista = listas.firstWhere(
      (l) => l['_id'] == idLista,
      orElse: () => {'titulo': 'Sin lista'},
    );
    return lista['titulo'] ?? 'Sin lista';
  }

  String _estadoLegible(String estado) {
    switch (estado.toLowerCase()) {
      case 'hecho':
        return 'HECHO';
      case 'en_progreso':
        return 'EN PROGRESO';
      case 'pendiente':
        return 'PENDIENTE';
      default:
        return estado.replaceAll('_', ' ').toUpperCase();
    }
  }

  Color _estadoColor(String estado) {
    switch (estado.toLowerCase()) {
      case 'hecho':
        return Colors.green;
      case 'en_progreso':
        return Colors.orange;
      case 'pendiente':
        return primaryColor;
      default:
        return mediumGrey;
    }
  }

  void _showAddListDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Nueva Lista / Etapa'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nombre de la lista',
            hintText: 'Ej. Planeación, Obra Civil, Equipos TI...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final text = controller.text.trim();
              if (text.isNotEmpty) {
                Navigator.pop(dialogContext);
                await addList(text);
              }
            },
            child: const Text('Crear Lista'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddOrEditTaskDialog({Map<String, dynamic>? existingTask}) async {
    if (listas.isEmpty) {
      await _ensureDefaultListExists();
    }
    if (!mounted) return;

    final isEditing = existingTask != null;
    final tituloCtrl = TextEditingController(
      text: isEditing ? (existingTask['titulo'] ?? '') : '',
    );
    final descCtrl = TextEditingController(
      text: isEditing ? (existingTask['descripcion'] ?? '') : '',
    );
    String selectedEstado = isEditing
        ? (existingTask['estado'] ?? 'pendiente')
        : 'pendiente';
    if (!['pendiente', 'en_progreso', 'hecho'].contains(selectedEstado)) {
      selectedEstado = 'pendiente';
    }

    String? selectedListId = isEditing
        ? existingTask['idLista']?.toString()
        : (listas.isNotEmpty ? listas.first['_id']?.toString() : null);
    if (listas.isNotEmpty &&
        !listas.any((l) => l['_id']?.toString() == selectedListId)) {
      selectedListId = listas.first['_id']?.toString();
    }

    final String currentMiembro =
        isEditing ? (existingTask['miembro'] ?? '') : '';
    List<String> selectedMembers = currentMiembro.isNotEmpty
        ? currentMiembro.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList()
        : [];

    DateTime? fechaInicio = isEditing && existingTask['fechaInicio'] != null
        ? DateTime.tryParse(existingTask['fechaInicio'])?.toLocal()
        : DateTime.now();
    DateTime? fechaVencimiento =
        isEditing && existingTask['fechaVencimiento'] != null
            ? DateTime.tryParse(existingTask['fechaVencimiento'])?.toLocal()
            : DateTime.now().add(const Duration(days: 3));

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setStateModal) {
          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            title: Text(
              isEditing ? 'Editar Tarjeta' : 'Nueva Tarjeta',
              style: TextStyle(
                color: primaryColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: tituloCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Título de la tarea *',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Descripción',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (listas.isNotEmpty)
                      DropdownButtonFormField<String>(
                        value: selectedListId,
                        decoration: const InputDecoration(
                          labelText: 'Lista / Etapa',
                          border: OutlineInputBorder(),
                        ),
                        items: listas.map((l) {
                          return DropdownMenuItem<String>(
                            value: l['_id']?.toString(),
                            child: Text(l['titulo'] ?? 'Sin título'),
                          );
                        }).toList(),
                        onChanged: (val) =>
                            setStateModal(() => selectedListId = val),
                      ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedEstado,
                      decoration: const InputDecoration(
                        labelText: 'Estado',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'pendiente',
                          child: Text('PENDIENTE'),
                        ),
                        DropdownMenuItem(
                          value: 'en_progreso',
                          child: Text('EN PROGRESO'),
                        ),
                        DropdownMenuItem(
                          value: 'hecho',
                          child: Text('HECHO (COMPLETADO)'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setStateModal(() => selectedEstado = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Área / Miembros responsables:',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: miembrosPredefinidos.map((m) {
                        final isSel = selectedMembers.contains(m);
                        return FilterChip(
                          label: Text(m, style: const TextStyle(fontSize: 12)),
                          selected: isSel,
                          selectedColor: primaryColor.withValues(alpha: 0.2),
                          checkmarkColor: primaryColor,
                          onSelected: (sel) {
                            setStateModal(() {
                              if (sel) {
                                selectedMembers.add(m);
                              } else {
                                selectedMembers.remove(m);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today, size: 16),
                            label: Text(
                              fechaInicio != null
                                  ? 'Inicio: ${DateFormat('dd/MM/yyyy').format(fechaInicio!)}'
                                  : 'Fecha Inicio',
                              style: const TextStyle(fontSize: 12),
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: dialogContext,
                                initialDate: fechaInicio ?? DateTime.now(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2035),
                              );
                              if (picked != null) {
                                setStateModal(() => fechaInicio = picked);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.event_busy, size: 16),
                            label: Text(
                              fechaVencimiento != null
                                  ? 'Vence: ${DateFormat('dd/MM/yyyy').format(fechaVencimiento!)}'
                                  : 'Fecha Entrega',
                              style: const TextStyle(fontSize: 12),
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: dialogContext,
                                initialDate: fechaVencimiento ?? DateTime.now(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2035),
                              );
                              if (picked != null) {
                                setStateModal(() => fechaVencimiento = picked);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text('Cancelar', style: TextStyle(color: darkGrey)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  final titulo = tituloCtrl.text.trim();
                  if (titulo.isEmpty || selectedListId == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('El título y la lista son obligatorios'),
                        backgroundColor: Colors.red,
                      ),
                    );
                    return;
                  }
                  Navigator.pop(dialogContext);
                  if (isEditing) {
                    await updateTaskFull(existingTask['_id'], {
                      'titulo': titulo,
                      'descripcion': descCtrl.text.trim(),
                      'estado': selectedEstado,
                      'idLista': selectedListId,
                      'miembro': selectedMembers.join(', '),
                      'fechaInicio': fechaInicio?.toUtc().toIso8601String(),
                      'fechaVencimiento':
                          fechaVencimiento?.toUtc().toIso8601String(),
                    });
                  } else {
                    await addTask(
                      title: titulo,
                      descripcion: descCtrl.text.trim(),
                      estado: selectedEstado,
                      idLista: selectedListId!,
                      miembro: selectedMembers.join(', '),
                      fechaInicio: fechaInicio,
                      fechaVencimiento: fechaVencimiento,
                    );
                  }
                },
                child: Text(isEditing ? 'Guardar Cambios' : 'Crear Tarjeta'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showTaskDetailsDialog(Map<String, dynamic> card) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: secondaryColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Text(
            card['titulo'] ?? 'Sin título',
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if ((card['descripcion'] ?? '').toString().isNotEmpty) ...[
                  _buildDetailRow(
                    Icons.description,
                    "Descripción",
                    card['descripcion'].toString(),
                  ),
                  Divider(color: lightGrey),
                ],
                _buildDetailRow(
                  Icons.list_alt,
                  "Lista / Etapa",
                  getTituloListaPorId(card['idLista']),
                ),
                Divider(color: lightGrey),
                _buildDetailRow(
                  Icons.person,
                  "Asignado a",
                  (card['miembro'] ?? '').toString().isNotEmpty
                      ? card['miembro'].toString()
                      : "Sin asignar",
                ),
                Divider(color: lightGrey),
                _buildDetailRow(
                  Icons.flag,
                  "Estado",
                  _estadoLegible((card['estado'] ?? 'pendiente').toString()),
                ),
                Divider(color: lightGrey),
                if (card['fechaInicio'] != null)
                  _buildDetailRow(
                    Icons.play_arrow,
                    "Fecha de Inicio",
                    DateFormat('dd/MM/yyyy')
                        .format(DateTime.parse(card['fechaInicio']).toLocal()),
                  ),
                if (card['fechaVencimiento'] != null)
                  _buildDetailRow(
                    Icons.event_busy,
                    "Fecha de Vencimiento",
                    DateFormat('dd/MM/yyyy').format(
                        DateTime.parse(card['fechaVencimiento']).toLocal()),
                  ),
                if (card['fechaCompletado'] != null)
                  _buildDetailRow(
                    Icons.check_circle,
                    "Fecha de Finalización",
                    DateFormat('dd/MM/yyyy HH:mm').format(
                        DateTime.parse(card['fechaCompletado']).toLocal()),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text("Cerrar", style: TextStyle(color: darkGrey)),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.edit, size: 16),
              label: const Text("Editar"),
              onPressed: () {
                Navigator.of(context).pop();
                _showAddOrEditTaskDialog(existingTask: card);
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailRow(IconData icon, String title, String content) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: primaryColor, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: darkGrey, fontWeight: FontWeight.bold),
                ),
                Text(content, style: TextStyle(color: textColor)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBoardScreenForRole() {
    switch (widget.roleMode) {
      case BoardRoleMode.operaciones:
        return TableroScreen22(processName: widget.processName);
      case BoardRoleMode.ar:
        return ARTScreen(processName: widget.processName);
      case BoardRoleMode.cont:
        return CONTScreen(processName: widget.processName);
      case BoardRoleMode.cx:
        return DSIScreen(processName: widget.processName);
      case BoardRoleMode.superUsuario:
        return TableroScreen(processName: widget.processName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredTasks = tasks.where((task) {
      final matchEstado = estadoFiltro == null ||
          task['estado']?.toString().toLowerCase() == estadoFiltro;
      final matchLista =
          listaFiltro == null || task['idLista']?.toString() == listaFiltro;
      return matchEstado && matchLista;
    }).toList();

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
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
          "Tabla de Tareas - ${widget.processName ?? ''}",
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Actualizar tabla',
            onPressed: () => _loadDataSilently(forceSetState: true),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.menu, color: Colors.white),
            onSelected: (String value) {
              if (value == 'tablero') {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => _buildBoardScreenForRole()),
                );
              } else if (value == 'cronograma') {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => PlannerScreen(
                      processName: widget.processName,
                      roleMode: widget.roleMode,
                    ),
                  ),
                );
              } else if (value == 'panel') {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => PanelTrello(
                      processName: widget.processName,
                      roleMode: widget.roleMode,
                    ),
                  ),
                );
              }
            },
            itemBuilder: (BuildContext context) => [
              PopupMenuItem<String>(
                value: 'tablero',
                child: Text('Tablero Kanban', style: TextStyle(color: textColor)),
              ),
              PopupMenuItem<String>(
                value: 'cronograma',
                child: Text('Cronograma', style: TextStyle(color: textColor)),
              ),
              PopupMenuItem<String>(
                value: 'panel',
                child:
                    Text('Panel de Gráficas', style: TextStyle(color: textColor)),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10),
            child: Wrap(
              spacing: 16,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Mostrando ${filteredTasks.length} de ${tasks.length} tarea(s)',
                  style: TextStyle(
                    color: darkGrey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButton<String?>(
                      value: listaFiltro,
                      dropdownColor: secondaryColor,
                      hint: Text(
                        'Filtrar por lista',
                        style: TextStyle(color: darkGrey),
                      ),
                      items: [
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(
                            'Todas las listas',
                            style: TextStyle(color: textColor),
                          ),
                        ),
                        ...listas.map(
                          (l) => DropdownMenuItem<String?>(
                            value: l['_id']?.toString(),
                            child: Text(
                              l['titulo'] ?? 'Sin título',
                              style: TextStyle(color: textColor),
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() => listaFiltro = value);
                      },
                    ),
                    const SizedBox(width: 16),
                    DropdownButton<String?>(
                      value: estadoFiltro,
                      dropdownColor: secondaryColor,
                      hint: Text(
                        'Filtrar por estado',
                        style: TextStyle(color: darkGrey),
                      ),
                      items: [
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(
                            'Todos los estados',
                            style: TextStyle(color: textColor),
                          ),
                        ),
                        DropdownMenuItem<String?>(
                          value: 'pendiente',
                          child: Text(
                            'Pendiente',
                            style: TextStyle(color: primaryColor),
                          ),
                        ),
                        DropdownMenuItem<String?>(
                          value: 'en_progreso',
                          child: const Text(
                            'En Progreso',
                            style: TextStyle(color: Colors.orange),
                          ),
                        ),
                        DropdownMenuItem<String?>(
                          value: 'hecho',
                          child: const Text(
                            'Hecho',
                            style: TextStyle(color: Colors.green),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() => estadoFiltro = value);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: secondaryColor,
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black12,
                  spreadRadius: 1,
                  blurRadius: 3,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'Tarjeta',
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Miembro',
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Lista',
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Estado (Click cambia)',
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'Inicio → Entrega',
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Acciones',
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: filteredTasks.isEmpty
                ? Center(
                    child: Text(
                      'No hay tareas para mostrar.',
                      style: TextStyle(color: darkGrey, fontSize: 16),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: filteredTasks.length,
                    itemBuilder: (context, index) {
                      final t = filteredTasks[index];
                      final titulo = t['titulo'] ?? 'Sin título';
                      final estado = (t['estado'] ?? 'pendiente').toString();
                      final miembro =
                          (t['miembro'] ?? '').toString().trim().isNotEmpty
                              ? t['miembro'].toString()
                              : 'Sin asignar';

                      final fechaInicioRaw = t['fechaInicio'];
                      final fechaFinRaw = t['fechaVencimiento'];

                      String fechas = 'Sin fecha';
                      if (fechaInicioRaw != null || fechaFinRaw != null) {
                        final inicio = fechaInicioRaw != null
                            ? DateTime.tryParse(fechaInicioRaw)?.toLocal()
                            : null;
                        final fin = fechaFinRaw != null
                            ? DateTime.tryParse(fechaFinRaw)?.toLocal()
                            : null;

                        String fmt(DateTime dt) =>
                            '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

                        final inicioStr = inicio != null ? fmt(inicio) : '—';
                        final finStr = fin != null ? fmt(fin) : '—';
                        fechas = '$inicioStr → $finStr';
                      }

                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: secondaryColor,
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black12,
                              spreadRadius: 1,
                              blurRadius: 3,
                              offset: Offset(0, 1),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: InkWell(
                                onTap: () => _showTaskDetailsDialog(t),
                                child: Text(
                                  titulo,
                                  style: TextStyle(
                                    color: primaryColor,
                                    fontWeight: FontWeight.w600,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                miembro,
                                style: TextStyle(color: textColor),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                getTituloListaPorId(t['idLista']),
                                style: TextStyle(color: textColor),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: InkWell(
                                onTap: () {
                                  final current = estado.toLowerCase();
                                  String nuevo = 'pendiente';
                                  if (current == 'pendiente') {
                                    nuevo = 'en_progreso';
                                  } else if (current == 'en_progreso') {
                                    nuevo = 'hecho';
                                  }
                                  updateTask(t['_id'], nuevo);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        _estadoColor(estado).withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    _estadoLegible(estado),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: _estadoColor(estado),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                fechas,
                                style: TextStyle(color: textColor, fontSize: 13),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.edit,
                                      color: Colors.blueGrey,
                                      size: 20,
                                    ),
                                    tooltip: 'Editar tarea',
                                    onPressed: () => _showAddOrEditTaskDialog(
                                      existingTask: t,
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.delete,
                                      color: primaryColor,
                                      size: 20,
                                    ),
                                    tooltip: 'Eliminar tarea',
                                    onPressed: () => deleteTask(t['_id']),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: ExpandableFab(
        onAddTarjeta: () => _showAddOrEditTaskDialog(),
        onAddLista: _showAddListDialog,
      ),
    );
  }
}

class ExpandableFab extends StatefulWidget {
  final VoidCallback onAddTarjeta;
  final VoidCallback onAddLista;
  const ExpandableFab({
    super.key,
    required this.onAddTarjeta,
    required this.onAddLista,
  });
  @override
  State<ExpandableFab> createState() => _ExpandableFabState();
}

class _ExpandableFabState extends State<ExpandableFab> {
  bool _open = false;
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (_open) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4.0),
            child: FloatingActionButton.extended(
              heroTag: 'addLista',
              icon: const Icon(Icons.playlist_add, color: Colors.white),
              label: const Text(
                'Nueva Lista',
                style: TextStyle(color: Colors.white),
              ),
              backgroundColor: Colors.grey[800],
              onPressed: () {
                setState(() => _open = false);
                widget.onAddLista();
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4.0),
            child: FloatingActionButton.extended(
              heroTag: 'addTarjeta',
              icon: const Icon(Icons.post_add, color: Colors.white),
              label: const Text(
                'Nueva Tarjeta',
                style: TextStyle(color: Colors.white),
              ),
              backgroundColor: primaryColor,
              onPressed: () {
                setState(() => _open = false);
                widget.onAddTarjeta();
              },
            ),
          ),
        ],
        FloatingActionButton(
          heroTag: 'main',
          backgroundColor: primaryColor,
          onPressed: () => setState(() => _open = !_open),
          child: Icon(_open ? Icons.close : Icons.add, color: Colors.white),
        ),
      ],
    );
  }
}