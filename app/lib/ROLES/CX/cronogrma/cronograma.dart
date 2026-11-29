import 'package:flutter/material.dart';
import 'package:login_app/super%20usario/cronogrma/cronograma.dart';
import 'package:login_app/super%20usario/panel/panel_graficas.dart';

class PlannerScreenCX extends StatelessWidget {
  final String? processName;
  const PlannerScreenCX({super.key, this.processName});

  @override
  Widget build(BuildContext context) {
    return PlannerScreen(
      processName: processName,
      roleMode: BoardRoleMode.cx,
    );
  }
}
