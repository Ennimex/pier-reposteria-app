// lib/ui/repartidor/widgets/repartidor_main_screen.dart
//
// Shell del módulo Repartidor (MVVM, Fase 5): bottom nav Entregas /
// Historial / Perfil. Es dueño del RepartidorViewModel que comparten las
// tres pestañas, hace la primera carga al abrir y vuelve a traer los datos
// cada vez que la app regresa del segundo plano.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/ui/core/state/tema_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/ui/animated_indexed_stack.dart';
import 'package:pier_reposteria/ui/core/ui/doble_atras_para_salir.dart';
import 'package:pier_reposteria/ui/core/ui/movimiento/movimiento.dart';
import 'package:pier_reposteria/ui/repartidor/view_model/repartidor_view_model.dart';
import 'package:pier_reposteria/ui/repartidor/widgets/entregas_screen.dart';
import 'package:pier_reposteria/ui/repartidor/widgets/historial_repartidor_screen.dart';
import 'package:pier_reposteria/ui/repartidor/widgets/perfil_repartidor_screen.dart';
import 'package:provider/provider.dart';

class RepartidorMainScreen extends StatefulWidget {
  /// [viewModel] solo se pasa en pruebas; en la app la pantalla crea el suyo.
  const RepartidorMainScreen({super.key, this.viewModel});

  final RepartidorViewModel? viewModel;

  @override
  State<RepartidorMainScreen> createState() => _RepartidorMainScreenState();
}

class _RepartidorMainScreenState extends State<RepartidorMainScreen> {
  late final RepartidorViewModel _vm =
      widget.viewModel ?? RepartidorViewModel(repo: context.read());
  late final AppLifecycleListener _cicloDeVida;
  int _index = 0;

  // «Presiona atrás otra vez para salir» en «Entregas» (#412).
  final DobleAtrasParaSalir _salida = DobleAtrasParaSalir();

  @override
  void initState() {
    super.initState();
    unawaited(_vm.cargar());
    // El repartidor guarda el celular mientras espera: al volver, lo que
    // llegó al pool o le asignaron entretanto tiene que estar en pantalla
    // sin que jale para refrescar.
    _cicloDeVida =
        AppLifecycleListener(onResume: () => unawaited(_vm.recargar()));
  }

  @override
  void dispose() {
    _cicloDeVida.dispose();
    _salida.dispose();
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Observa el tema de temporada: repinta la pantalla si cambia la paleta
    context.watch<TemaProvider>();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _alAtras();
      },
      child: _pantalla(),
    );
  }

  /// Atrás en la raíz del repartidor (#412): en otra pestaña regresa a
  /// «Entregas»; ahí, el primero avisa y el segundo, en menos de 2 s, sale.
  Future<void> _alAtras() async {
    if (_index != 0) {
      setState(() => _index = 0);
      _salida.olvidar();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    await _salida.atras(context);
  }

  Widget _pantalla() {
    return Scaffold(
      backgroundColor: AppColors.pierArena,
      body: SafeArea(
        bottom: false,
        child: AnimatedIndexedStack(
          index: _index,
          // Deslizar entre pestañas (fling); equivale a tocar la pestaña
          onSwipeToIndex: (i) => setState(() => _index = i),
          children: [
            EntregasScreen(viewModel: _vm),
            HistorialRepartidorScreen(viewModel: _vm),
            PerfilRepartidorScreen(viewModel: _vm),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        selectedItemColor: AppColors.pierVerde,
        unselectedItemColor: AppColors.textSecondary,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        elevation: 10,
        selectedLabelStyle:
            const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        unselectedLabelStyle: const TextStyle(fontSize: 12),
        // IconoPestana en las dos ranuras (mismo estado): al elegir la
        // pestaña crece una píldora detrás del ícono y el ícono da un pop;
        // al dejarla, la píldora se encoge y se apaga.
        items: const [
          BottomNavigationBarItem(
            icon: IconoPestana(LucideIcons.truck, activo: false),
            activeIcon: IconoPestana(LucideIcons.truck),
            label: 'Entregas',
          ),
          BottomNavigationBarItem(
            icon: IconoPestana(LucideIcons.history, activo: false),
            activeIcon: IconoPestana(LucideIcons.history),
            label: 'Historial',
          ),
          BottomNavigationBarItem(
            icon: IconoPestana(LucideIcons.user, activo: false),
            activeIcon: IconoPestana(LucideIcons.user),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}
