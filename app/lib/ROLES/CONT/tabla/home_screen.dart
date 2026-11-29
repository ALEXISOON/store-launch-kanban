import 'package:flutter/material.dart';
import 'package:login_app/super%20usario/panel/panel_graficas.dart';
import 'package:login_app/super%20usario/tabla/home_screen.dart';

class KanbanTaskManagerCont extends StatelessWidget {
  final String? processName;
  const KanbanTaskManagerCont({super.key, this.processName});

  @override
  Widget build(BuildContext context) {
    return KanbanTaskManager(
      processName: processName,
      roleMode: BoardRoleMode.cont,
    );
  }
}