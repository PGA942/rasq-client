import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'plusedit_model.dart';

final plusEditRaiEditorsProvider = Provider<PlusEditRaiEditors>(
  (ref) => PlusEditRaiEditors(),
);

/// Contains only mounted editors. Every request resolves the current editor
/// again so changes never target a project that has already been closed.
class PlusEditRaiEditors {
  final _editors = <Object, PlusEditRaiEditor? Function()>{};

  void register(Object owner, PlusEditRaiEditor? Function() editor) =>
      _editors[owner] = editor;
  void unregister(Object owner) => _editors.remove(owner);

  PlusEditRaiEditor? get current {
    for (final read in _editors.values.toList().reversed) {
      final editor = read();
      if (editor != null) return editor;
    }
    return null;
  }
}

class PlusEditRaiEditor {
  const PlusEditRaiEditor({
    required this.project,
    required this.selected,
    required this.at,
    required this.seek,
    required this.select,
    required this.update,
  });

  final PlusEditProject project;
  final String? selected;
  final Duration at;
  final void Function(Duration) seek;
  final void Function(String) select;
  final void Function(PlusEditProject) update;
}
