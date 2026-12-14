import 'package:flutter/widgets.dart';

import 'mesh_controller.dart';

/// Acil durum ağına her ekrandan ulaşmak için: `MeshScope.of(context)`.
/// `AppScope` ile aynı yol: `InheritedNotifier`, ekranlar `ListenableBuilder` ile dinler.
class MeshScope extends InheritedNotifier<MeshController> {
  const MeshScope({
    super.key,
    required MeshController mesh,
    required super.child,
  }) : super(notifier: mesh);

  static MeshController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MeshScope>()!.notifier!;

  /// Dinlemeden okumak için (buton içinde).
  static MeshController read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<MeshScope>()!.notifier!;
}
