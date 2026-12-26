import 'package:flutter/material.dart';

import 'screens/home_page.dart';

void main() {
  runApp(const ControlGastosApp());
}

class ControlGastosApp extends StatelessWidget {
  const ControlGastosApp({super.key});

  @override
  Widget build(BuildContext context) {
    const fondoAzulOscuro = Color(0xFF0A1120);
    const superficieAzul = Color(0xFF101C33);
    const tarjetaAzul = Color(0xFF152642);
    const azulPrincipal = Color(0xFF3B82F6);
    const azulSecundario = Color(0xFF1E3A66);
    const bordeAzul = Color(0xFF284675);

    final colorScheme = ColorScheme.dark(
      primary: azulPrincipal,
      onPrimary: Colors.white,
      primaryContainer: azulSecundario,
      onPrimaryContainer: const Color(0xFFDCEBFF),
      secondary: const Color(0xFF60A5FA),
      onSecondary: const Color(0xFF071326),
      secondaryContainer: azulSecundario,
      onSecondaryContainer: const Color(0xFFDCEBFF),
      surface: superficieAzul,
      onSurface: const Color(0xFFE8F0FE),
      onSurfaceVariant: const Color(0xFF9FB4D6),
      surfaceContainerHighest: tarjetaAzul,
      outline: bordeAzul,
      outlineVariant: const Color(0xFF1F365C),
    );

    return MaterialApp(
      title: 'Ordená tus finanzas',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: fondoAzulOscuro,
        appBarTheme: const AppBarTheme(
          backgroundColor: fondoAzulOscuro,
          foregroundColor: Color(0xFFE8F0FE),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: tarjetaAzul,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: superficieAzul,
          surfaceTintColor: Colors.transparent,
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: tarjetaAzul,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: azulPrincipal,
          foregroundColor: Colors.white,
        ),
        dividerTheme: const DividerThemeData(
          color: bordeAzul,
          thickness: 0.7,
        ),
      ),
      home: const HomePage(),
    );
  }
}
