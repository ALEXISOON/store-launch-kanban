import 'package:flutter/material.dart';
import 'package:login_app/super%20usario/panel/panel_graficas.dart';
import 'package:login_app/super%20usario/tabla/home_screen.dart';

class KanbanTaskManagerCX extends StatelessWidget {
  final String? processName;
  const KanbanTaskManagerCX({super.key, this.processName});

  @override
  Widget build(BuildContext context) {
    return KanbanTaskManager(
      processName: processName,
      roleMode: BoardRoleMode.cx,
    );
  }
}