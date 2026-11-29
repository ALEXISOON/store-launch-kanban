import 'package:flutter/material.dart';
import 'package:login_app/super%20usario/panel/panel_graficas.dart';

class PanelTrelloCont extends StatelessWidget {
  final String? processName;
  const PanelTrelloCont({Key? key, this.processName}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return PanelTrello(
      processName: processName,
      roleMode: BoardRoleMode.cont,
    );
  }
}
