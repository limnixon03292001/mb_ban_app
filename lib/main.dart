import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/app_dependencies.dart';

void main() {
  runApp(AppBlockerApp(dependencies: AppDependencies.create()));
}
