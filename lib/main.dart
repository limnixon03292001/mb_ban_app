import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/app_dependencies.dart';

void main() {
  _registerFontLicenses();
  runApp(AppBlockerApp(dependencies: AppDependencies.create()));
}

/// The bundled fonts' OFL licences, shown on Flutter's licences page.
void _registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (font, file) in [
      ('Bricolage Grotesque', 'BricolageGrotesque-OFL.txt'),
      ('Figtree', 'Figtree-OFL.txt'),
    ]) {
      final text = await rootBundle.loadString('assets/fonts/$file');
      yield LicenseEntryWithLineBreaks([font], text);
    }
  });
}
